CREATE OR REPLACE PACKAGE BODY APEX_APP_DEPLOY IS

-- ####################################################################################################

-- ====================================================================================================
-- CLOB to BLOB converter
-- ----------------------------------------------------------------------------------------------------
FUNCTION clob_to_blob(
  p_clob                IN  CLOB
) RETURN BLOB IS
    l_blob              BLOB;
    l_dest_offset       INTEGER := 1;
    l_src_offset        INTEGER := 1;
    l_lang_context      INTEGER := DBMS_LOB.default_lang_ctx;
    l_warning           INTEGER;
BEGIN
    IF p_clob IS NULL THEN
        RETURN NULL;
    END IF;
    DBMS_LOB.createtemporary(l_blob, TRUE);
    DBMS_LOB.converttoblob(
        dest_lob     => l_blob,
        src_clob     => p_clob,
        amount       => DBMS_LOB.lobmaxsize,
        dest_offset  => l_dest_offset,
        src_offset   => l_src_offset,
        blob_csid    => DBMS_LOB.default_csid,
        lang_context => l_lang_context,
        warning      => l_warning
    );
    RETURN l_blob;
END;

-- ====================================================================================================
-- BLOB to CLOB converter
-- ----------------------------------------------------------------------------------------------------
FUNCTION blob_to_clob(
  p_blob                IN  BLOB
) RETURN CLOB IS
    l_clob              CLOB;
    l_dest_offset       INTEGER := 1;
    l_src_offset        INTEGER := 1;
    l_lang_context      INTEGER := DBMS_LOB.default_lang_ctx;
    l_warning           INTEGER;
BEGIN
    IF p_blob IS NULL THEN
        RETURN NULL;
    END IF;
    DBMS_LOB.createtemporary(lob_loc => l_clob, cache => FALSE);
    DBMS_LOB.converttoclob(
        dest_lob     => l_clob,
        src_blob     => p_blob,
        amount       => DBMS_LOB.lobmaxsize,
        dest_offset  => l_dest_offset,
        src_offset   => l_src_offset,
        blob_csid    => DBMS_LOB.default_csid, -- vagy pl. NLS_CHARSET_ID('AL32UTF8')
        lang_context => l_lang_context,
        warning      => l_warning
    );
    RETURN l_clob;
END;

-- ====================================================================================================
-- Is the ORDS module installed
-- ----------------------------------------------------------------------------------------------------
FUNCTION is_module_exists RETURN BOOLEAN IS
  l_temp        NUMBER;
BEGIN
  SELECT 1 INTO l_temp FROM user_ords_modules t WHERE t.name = GC_ORDS_MODULE_NAME;
  RETURN TRUE;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN FALSE;
END;

-- ====================================================================================================
-- Getter for ORDS backup oauth client name
-- ----------------------------------------------------------------------------------------------------
FUNCTION get_backup_oauth_client_name RETURN VARCHAR2 IS
BEGIN
  RETURN GC_ORDS_BK_OAUTH_CLIENT_NAME;
END;

-- ====================================================================================================
-- Getter for ORDS deploy oauth client name
-- ----------------------------------------------------------------------------------------------------
FUNCTION get_deploy_oauth_client_name RETURN VARCHAR2 IS
BEGIN
  RETURN GC_ORDS_OAUTH_CLIENT_NAME;
END;

-- ====================================================================================================
PROCEDURE set_workspace(
  p_workspace           IN  VARCHAR2
) IS
BEGIN
    IF p_workspace IS NULL THEN
        RAISE_APPLICATION_ERROR(-20000, 'The Apex workspace name not defined!');
    END IF;
    APEX_UTIL.set_workspace( p_workspace );
    APEX_APPLICATION_INSTALL.set_workspace( p_workspace );
END;

-- ====================================================================================================
FUNCTION build_component_list(
  p_application_id      IN  VARCHAR2,
  p_components          IN  VARCHAR2
) RETURN VARCHAR2 IS
    v_item              APEX_T_VARCHAR2;
    v_temp              VARCHAR2(32767);
    FUNCTION find_id_by_type_and_name(
      p_application_id  IN  VARCHAR2,
      p_item_type_name  IN  VARCHAR2,
      p_item_name       IN  VARCHAR2
    ) RETURN VARCHAR2 IS
        v_item_id       NUMBER;
    BEGIN
        IF UPPER(p_item_type_name) = UPPER('PAGE') THEN
            RETURN p_item_type_name || ':' || p_item_name;
        END IF;
        SELECT t.id INTO v_item_id FROM apex_appl_export_comps t WHERE t.application_id = p_application_id AND UPPER(t.type_name) = UPPER(p_item_type_name) AND UPPER(t.name) = UPPER(p_item_name);
        RETURN p_item_type_name || ':' || v_item_id;
    EXCEPTION
        WHEN no_data_found THEN
            RAISE_APPLICATION_ERROR(-20000, 'Not found component! (type=' || p_item_type_name || ', name=' || p_item_name || ')');
    END;
BEGIN
    FOR rec IN (SELECT t.column_value AS item FROM APEX_STRING.split(LTRIM(RTRIM(p_components)),',') t) LOOP
        v_item := APEX_STRING.split( rec.item, ':' );
        v_temp := CASE WHEN v_temp IS NULL THEN NULL ELSE v_temp || ',' END || find_id_by_type_and_name( p_application_id, v_item(1), v_item(2) );
    END LOOP;
    RETURN v_temp;
END;

-- ####################################################################################################

-- ====================================================================================================
PROCEDURE delete(
  p_in_workspace        IN  VARCHAR2 DEFAULT NULL,
  p_application_id      IN  NUMBER
) IS
BEGIN
    set_workspace( p_workspace => p_in_workspace );
    APEX_APPLICATION_INSTALL.remove_application( p_application_id => p_application_id );
END;

-- ====================================================================================================
PROCEDURE export(
  p_application_id      IN  VARCHAR2,
  p_components          IN  VARCHAR2,
  p_mimetype            IN  VARCHAR2
) IS
    c_is_components     CONSTANT BOOLEAN := (p_components IS NOT NULL);
    l_files_sql         apex_t_export_files;
    l_files             apex_t_export_files;
    l_components        apex_t_varchar2;
    l_blob              BLOB;
    l_as_zip            BOOLEAN := LOWER( p_mimetype ) = 'application/zip';
    l_download_filename VARCHAR2(100) := 'f' || p_application_id || CASE WHEN c_is_components THEN '_components' ELSE NULL END;
BEGIN
    IF c_is_components THEN
        l_components := APEX_STRING.split( build_component_list(p_application_id, p_components), ',' );
    END IF;

    IF l_as_zip THEN
        l_files_sql := APEX_EXPORT.get_application(
            p_application_id => TO_NUMBER( p_application_id ),
            p_type           => APEX_EXPORT.c_type_application_source,
            p_components     => l_components );
    END IF;

    l_files := APEX_EXPORT.get_application(
        p_application_id => TO_NUMBER( p_application_id ),
        p_type           => CASE WHEN l_as_zip THEN APEX_EXPORT.c_type_readable_yaml ELSE APEX_EXPORT.c_type_application_source END,
        p_components     => l_components );

    DBMS_LOB.createtemporary(
        lob_loc => l_blob,
        cache   => TRUE,
        dur     => DBMS_LOB.call );

    IF l_as_zip THEN
/*        APEX_ZIP.add_file(
            p_zipped_blob => l_blob,
            p_file_name   => l_files_sql(1).name,
            p_content     => clob_to_blob(l_files_sql(1).contents) );
*/
        FOR i IN 1 .. l_files.count LOOP
            APEX_ZIP.add_file(
                p_zipped_blob => l_blob,
                p_file_name   => l_files(i).name,
                p_content     => clob_to_blob(l_files(i).contents) );
        END LOOP;
        APEX_ZIP.finish( l_blob );
        l_download_filename := l_download_filename || '.zip';
        OWA_UTIL.mime_header( 'application/zip', false );
    ELSE
        l_blob := clob_to_blob( l_files(1).contents );
        l_download_filename := l_download_filename || '.sql';
        OWA_UTIL.mime_header( 'application/sql', false );
    END IF;
    G_LAST_FILE_NAME := l_download_filename;
    G_LAST_FILE := l_files;

    HTP.p( 'Content-Length: ' || DBMS_LOB.getlength( l_blob ) );
    HTP.p( 'Content-Disposition: attachment; filename=' || l_download_filename );
    OWA_UTIL.http_header_close;
    WPG_DOCLOAD.download_file( l_blob );
END;

-- ====================================================================================================
PROCEDURE import(
  p_export_file         IN  BLOB,
  p_mimetype            IN  VARCHAR2,
  p_to_workspace        IN  VARCHAR2 DEFAULT NULL,
  p_application_id      IN  NUMBER DEFAULT NULL
) IS
    l_files             apex_t_export_files := apex_t_export_files();
    l_zip_files         APEX_ZIP.t_files;
BEGIN
    set_workspace( p_workspace => p_to_workspace );

    IF LOWER( p_mimetype ) = 'application/zip' THEN
        l_zip_files := APEX_ZIP.get_files( p_zipped_blob => p_export_file, p_only_files  => TRUE );
        l_files.extend( l_zip_files.count );
        FOR i IN 1 .. l_zip_files.count LOOP
            l_files( i ) := apex_t_export_file(
                l_zip_files( i ),
                blob_to_clob(
                    APEX_ZIP.get_file_content(
                        p_zipped_blob => p_export_file, p_file_name => l_zip_files(i) ) ) );
        END LOOP;
    ELSE
        l_files.extend(1);
        l_files(1) := apex_t_export_file( 'import-data.sql', blob_to_clob( p_export_file ) );
    END IF;

    APEX_APPLICATION_INSTALL.set_application_id( p_application_id => p_application_id );
    APEX_APPLICATION_INSTALL.install( p_source => l_files, p_overwrite_existing => TRUE );
END;

END;
/
