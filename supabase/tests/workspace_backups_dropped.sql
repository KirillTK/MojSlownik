-- The 2026-11-21 backup tables are gone (migration 20261203120000_drop_workspace_backups), the private
-- schema and its trigger function stay. One transaction that is rolled back.

begin;

do $$
begin
    assert to_regclass('private.words_backup_20261121') is null, 'words backup dropped';
    assert to_regclass('private.folders_backup_20261121') is null, 'folders backup dropped';
    assert to_regprocedure('private.set_server_updated_at()') is not null, 'trigger function stays';
end $$;

rollback;
