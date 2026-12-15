-- Atomically claim each notification/device delivery to prevent concurrent webhook sends.
ALTER TABLE public.push_delivery_attempts
  DROP CONSTRAINT IF EXISTS push_delivery_attempts_status_check;
ALTER TABLE public.push_delivery_attempts
  ADD CONSTRAINT push_delivery_attempts_status_check
  CHECK (status = ANY (ARRAY['pending'::text, 'sending'::text, 'sent'::text, 'failed'::text]));

CREATE OR REPLACE FUNCTION public.claim_push_delivery_attempt(
  p_notification_id uuid,
  p_device_token_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  claimed boolean := false;
BEGIN
  INSERT INTO public.push_delivery_attempts (
    notification_id, device_token_id, status, attempts, last_error, updated_at
  )
  VALUES (
    p_notification_id, p_device_token_id, 'sending', 1, NULL, now()
  )
  ON CONFLICT (notification_id, device_token_id)
  DO UPDATE SET
    status = 'sending',
    attempts = public.push_delivery_attempts.attempts + 1,
    last_error = NULL,
    updated_at = now()
  WHERE public.push_delivery_attempts.status <> 'sent'
    AND public.push_delivery_attempts.attempts < 3
    AND (
      public.push_delivery_attempts.status <> 'sending'
      OR public.push_delivery_attempts.updated_at < now() - interval '2 minutes'
    )
  RETURNING true INTO claimed;

  RETURN COALESCE(claimed, false);
END;
$$;

REVOKE ALL ON FUNCTION public.claim_push_delivery_attempt(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_push_delivery_attempt(uuid, uuid) TO service_role;