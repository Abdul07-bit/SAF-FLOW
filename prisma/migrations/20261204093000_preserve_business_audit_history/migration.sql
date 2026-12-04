-- Keep immutable audit records and their original tenant IDs after a business is deleted.
ALTER TABLE "audit_logs" DROP CONSTRAINT "audit_logs_tenant_id_fkey";
