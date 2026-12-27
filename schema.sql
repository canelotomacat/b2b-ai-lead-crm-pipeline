-- ============================================================================
-- B2B AI Lead Qualification & CRM Pipeline — PostgreSQL / Supabase Schema
-- Compatible with WF1 (Lead Intake), WF2 (Telegram CRM Actions), WF3 (SLA Monitor)
-- ============================================================================

-- 1. Main CRM table: leads
CREATE TABLE IF NOT EXISTS public.leads (
    id                  BIGSERIAL PRIMARY KEY,
    name                TEXT,
    email               TEXT NOT NULL,
    email_normalized    TEXT NOT NULL,
    company             TEXT,
    website             TEXT,
    message             TEXT NOT NULL,
    source              TEXT NOT NULL DEFAULT 'webhook',

    -- AI qualification outputs (populated by WF1)
    tier                TEXT CHECK (tier IN ('Hot', 'Warm', 'Low', 'Spam')),
    score               INTEGER CHECK (score >= 0 AND score <= 100),
    ai_summary          TEXT,
    ai_reply_draft      TEXT,

    -- CRM lifecycle & Telegram / SLA state (managed by WF1, WF2, WF3)
    status              TEXT NOT NULL DEFAULT 'new'
                        CHECK (status IN ('new', 'qualified_pending', 'in_progress', 'qualified', 'spam')),
    telegram_message_id BIGINT,
    sla_escalated       BOOLEAN NOT NULL DEFAULT FALSE,

    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Immutable audit trail: lead_events
CREATE TABLE IF NOT EXISTS public.lead_events (
    id          BIGSERIAL PRIMARY KEY,
    lead_id     BIGINT NOT NULL REFERENCES public.leads(id) ON DELETE CASCADE,
    event_type  TEXT NOT NULL CHECK (
                    event_type IN (
                        'ai_scored',
                        'duplicate_skipped',
                        'email_sent',
                        'email_dry_run',
                        'sla_escalated',
                        'status_changed'
                    )
                ),
    payload     JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Performance indexes matching exact query patterns in WF1 / WF3
CREATE INDEX IF NOT EXISTS idx_leads_email_norm_created
    ON public.leads (email_normalized, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_leads_sla_overdue
    ON public.leads (status, tier, created_at)
    WHERE sla_escalated = FALSE;

CREATE INDEX IF NOT EXISTS idx_lead_events_lead_id
    ON public.lead_events (lead_id, created_at DESC);

-- 4. Auto-update updated_at on every UPDATE to leads
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_leads_set_updated_at ON public.leads;
CREATE TRIGGER trg_leads_set_updated_at
    BEFORE UPDATE ON public.leads
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();
