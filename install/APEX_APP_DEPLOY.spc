CREATE OR REPLACE PACKAGE APEX_APP_DEPLOY IS

-- ####################################################################################################
-- ORDS Module installation configuration

  -- Backup
  GC_ORDS_BK_MODULE_NAME               CONSTANT VARCHAR2(1000) := 'apex.app.backup';
  GC_ORDS_BK_MODULE_PATH               CONSTANT VARCHAR2(1000) := 'backup/app/';
  GC_ORDS_BK_PRIVILEGE_NAME            CONSTANT VARCHAR2(1000) := 'apex.app.backup.priv';
  GC_ORDS_BK_ROLE_NAME                 CONSTANT VARCHAR2(1000) := 'ORDS_ROLE_BACKUP';
  GC_ORDS_BK_OAUTH_CLIENT_NAME         CONSTANT VARCHAR2(1000) := 'APEX Apps Backup Client Credential';
  GC_ORDS_BK_OAUTH_ROLE_NAME           CONSTANT VARCHAR2(1000) := 'apex.app.backup.oauth.role';
  GC_ORDS_BK_OAUTH_PRIVILEGE_NAME      CONSTANT VARCHAR2(1000) := 'apex.app.backup.oauth.priv';

  -- Deployment
  GC_ORDS_MODULE_NAME                  CONSTANT VARCHAR2(1000) := 'apex.app.deploy';
  GC_ORDS_MODULE_PATH                  CONSTANT VARCHAR2(1000) := 'deploy/app/';
  GC_ORDS_PRIVILEGE_NAME               CONSTANT VARCHAR2(1000) := 'apex.app.deploy.priv';
  GC_ORDS_ROLE_NAME                    CONSTANT VARCHAR2(1000) := 'ORDS_ROLE_DEPLOY';
  GC_ORDS_OAUTH_CLIENT_NAME            CONSTANT VARCHAR2(1000) := 'APEX Apps Deployment Client Credential';
  GC_ORDS_OAUTH_ROLE_NAME              CONSTANT VARCHAR2(1000) := 'apex.app.deploy.oauth.role';
  GC_ORDS_OAUTH_PRIVILEGE_NAME         CONSTANT VARCHAR2(1000) := 'apex.app.deploy.oauth.priv';

  G_LAST_FILE_NAME                     VARCHAR2(1000);
  G_LAST_FILE                          apex_t_export_files;

-- ####################################################################################################

-- ====================================================================================================
-- Is the ORDS module installed
-- ----------------------------------------------------------------------------------------------------
FUNCTION is_module_exists RETURN BOOLEAN;

-- ====================================================================================================
-- Getter for ORDS backup oauth client name
-- ----------------------------------------------------------------------------------------------------
FUNCTION get_backup_oauth_client_name RETURN VARCHAR2;

-- ====================================================================================================
-- Getter for ORDS deploy oauth client name
-- ----------------------------------------------------------------------------------------------------
FUNCTION get_deploy_oauth_client_name RETURN VARCHAR2;

-- ====================================================================================================
-- Delete Apex application
--
-- Parameters:
--   p_in_workspace       if provided, delete application in this workspace
--   p_application_id     Application ID to be deleted; extension will be ignored.
-- ----------------------------------------------------------------------------------------------------
PROCEDURE delete(
  p_in_workspace        IN  VARCHAR2 DEFAULT NULL,
  p_application_id      IN  NUMBER
);

-- ====================================================================================================
-- Export Apex application or application components, as SQL or ZIP file.
--
-- Parameters:
--   p_application_id     Application ID to be exported
--   p_components         Only export the specified components; use syntax
--                        of APEX_EXPORT.GET_APPLICATION procedure; components
--                        separated by comma.
--   p_mimetype           mimetype of the expected target file. Supports .sql or .zip
--                        and .json in the future. Overrides the suffix specified
--                        in p_application_file.
-- ----------------------------------------------------------------------------------------------------
PROCEDURE export(
  p_application_id      IN  VARCHAR2,
  p_components          IN  VARCHAR2,
  p_mimetype            IN  VARCHAR2
);

-- ====================================================================================================
-- Import Apex application or application components, as SQL or ZIP file
--
-- Parameters:
--   p_export_file        Export file
--   p_mimetype           Mime Type of the export file, to determine whether
--                        this is ZIP or SQL
--   p_application_id     Import file as this application ID
--   p_to_workspace       if provided, import into this workspace
-- ----------------------------------------------------------------------------------------------------
PROCEDURE import(
  p_export_file         IN  BLOB,
  p_mimetype            IN  VARCHAR2,
  p_to_workspace        IN  VARCHAR2 DEFAULT NULL,
  p_application_id      IN  NUMBER DEFAULT NULL
);

END;
/
