-- Drops the one-off backups taken by 20261121090000_language_workspaces. They are superseded:
-- workspaces have been in use since and the app is not in production. They have no foreign key to
-- auth.users, so after an account deletion (auth.admin.deleteUser cascades every public table) they
-- would keep the deleted user's words and folders forever.
-- Schema `private` and private.set_server_updated_at() stay.

drop table private.words_backup_20261121, private.folders_backup_20261121;
