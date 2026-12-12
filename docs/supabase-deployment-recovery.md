# Supabase settings deployment recovery

An apply that fails with `Project Services Unhealthy` and an unhealthy `realtime` service is
blocked by the Supabase provider's readiness check: before it updates the Auth configuration, it
checks that the project and its services are ready. This error alone does not mean the email HTML
is invalid or that the new email template was installed.

The Supabase project module allows 15 minutes for settings create/update readiness waits. This is
recovery tolerance, not a fix for a persistently unhealthy service. Health checks remain enabled.
Supabase Realtime is a Supabase service, unrelated to Mentroo's own `collab` service on AWS: don't
change or restart anything in AWS because this message names `realtime`.

## Recovery steps

1. Check the affected Supabase project's dashboard status and service diagnostics. The failed run
   identifies the project reference. Check [Supabase status](https://status.supabase.com/) for a
   broader incident if needed.
2. Once the service has recovered, rerun the infrastructure workflow for the intended environment.
   Let the normal workflow refresh and plan again, and review the new plan: don't assume a failed
   apply rolled back every operation.
3. If the next attempt still fails after the longer wait, inspect the project's logs and contact
   Supabase support with the project reference, the failed HCP run link, the failure time and the
   exact service-health error. Never include SMTP passwords, database passwords, access tokens or a
   complete sensitive Terraform plan in a public issue.
4. After success, check the Auth email subject and template with a real sign-in.

Don't remove and recreate the project, remove Terraform state, disable safety checks or keep
retrying every apply error as a workaround. A project restart can interrupt connections and needs
a deliberate decision rather than an automatic retry.
