# Discourse Brevo Events

For Discourse forums that send email through [Brevo](https://www.brevo.com).
Brevo keeps bounces, blocks and unsubscribes to itself. This plugin receives them.

- **Bounces and blocks** mark the email as bounced in the admin email log and
  raise the member's bounce score, as Discourse does for other mail services.
  The details icon there shows the reason Brevo gave.
  A member who reaches `bounce_score_threshold` stops getting most emails.
- **Unsubscribes and spam complaints** turn off the member's digests, and are
  recorded in the staff action log. Nothing else on the account changes.
- **Figures** in the admin area show what the forum sent each day next to what
  Brevo reported.

Counting starts when the webhook is added. For older events, see below.

## Install

1. Add the plugin to the container's yml file, next to your other plugins:

   ```yaml
   hooks:
     after_code:
       - exec:
           cd: $home/plugins
           cmd:
             - git clone https://github.com/toejam34/discourse-brevo-events.git
   ```

2. Rebuild the container.
3. Go to Admin > Plugins > Brevo events > Figures and copy the webhook address.
4. In Brevo, go to Settings > Transactional emails > Webhook, add a webhook with
   that address, and tick: sent, delivered, deferred, soft bounce, hard bounce,
   blocked, invalid email, error, complaint (spam) and unsubscribed.

The address contains a secret. To change it, clear `brevo_events_token`, open
Figures again and put the new address in Brevo.

## Importing older events

1. In Brevo, go to Transactional > Logs, choose the dates and press Download CSV.
2. In Figures, under Import older events, choose that file. You see how many new
   events it holds, and which members would reach the bounce limit.
3. Press Import.

Imported bounces and unsubscribes have the same effect as new ones. Events the
forum already has are skipped, so the same file can be imported twice. The file
doesn't hold the reasons for bounces. Times are read in your own time zone.

## Unblocking someone

Brevo itself stops all email, including login codes, to an address that hard
bounced or unsubscribed. The plugin can't undo that. Unblock the address in
Brevo under Settings > Transactional emails > Blocked or unsubscribed contacts,
then reset the bounce score on the member's admin page.
