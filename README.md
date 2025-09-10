
# ping2uptimekuma

Lightweight Bash script that pings a target host and pushes status/latency to Uptime Kuma. Includes URL-encoded parameters, HTTP status code logging, retries for transient errors, and timestamped logs to help diagnose DNS/connection hiccups.

## Features
- Ping reachability with average latency extraction.
- Push results to Uptime Kuma (HTTP status included in logs).
- Curl retries, connect timeouts, and safe URL encoding.
- Clean, timestamped logs suitable for cron or systemd.
- Optional hardening tips (IPv4 forcing, locking, log rotation).

## Prerequisites
- Bash (typically preinstalled).
- curl (7.76+ recommended for `--retry-all-errors`; optional).
- ping (iputils or busybox).
- An Uptime Kuma “Push” monitor URL (looks like `https://.../api/push/<token>`).

## Installation
1. Create the script file:
   - Save your script as `ping2uptimekuma.sh` (or another name) and put it somewhere executable, e.g. `/usr/local/bin/ping2uptimekuma.sh`.
2. Make it executable:
   ```
   sudo chmod +x /usr/local/bin/ping2uptimekuma.sh
   ```
3. Test it manually:
   ```
   /usr/local/bin/ping2uptimekuma.sh
   ```

## Configuration
Edit the variables at the top of the script:
- `TARGET_IP="8.8.8.8"` — Host to ping.
- `UPTIME_KUMA_URL="https://your-kuma-domain/api/push/<token>"` — Your Push URL.
- `PING_COUNT`, `PING_TIMEOUT` — Ping behavior.
- `CURL_TIMEOUT`, `CURL_RETRIES` — Push behavior and resilience.

Tips:
- If you suspect IPv6-related resolution issues, consider adding `-4` to curl calls in the script.
- Use locking when running via cron to avoid overlap on slow networks.

## Run via cron (every minute)
The simplest cron entry runs the script each minute and appends to a log file.

1. Open your crontab:
   ```
   crontab -e
   ```
2. Add one of the following lines:

- Basic (every minute, log to file):
  ```
  * * * * * /usr/local/bin/ping2uptimekuma.sh >> /var/log/ping2uptimekuma.log 2>&1
  ```

- With PATH (if cron env is minimal):
  ```
  * * * * * PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin /usr/local/bin/ping2uptimekuma.sh >> /var/log/ping2uptimekuma.log 2>&1
  ```

- With lock to avoid overlapping runs on slow networks:
  ```
  * * * * * /usr/bin/flock -n /tmp/kuma-ping.lock /usr/local/bin/ping2uptimekuma.sh >> /var/log/ping2uptimekuma.log 2>&1
  ```

### Optional: log rotation
If you log to a file, configure logrotate to keep logs tidy.

1. Create `/etc/logrotate.d/ping2uptimekuma`:
   ```
   /var/log/ping2uptimekuma.log {
     weekly
     rotate 8
     compress
     missingok
     notifempty
     create 0640 root root
   }
   ```
2. Test:
   ```
   sudo logrotate -d /etc/logrotate.conf
   ```

## Run via systemd (alternative to cron)
Use systemd service + timer for more control and journal logging.

1. Service unit `/etc/systemd/system/ping2uptimekuma.service`:
   ```
   [Unit]
   Description=Uptime Kuma Ping Pusher

   [Service]
   Type=oneshot
   ExecStart=/usr/local/bin/ping2uptimekuma.sh
   ```
2. Timer unit `/etc/systemd/system/ping2uptimekuma.timer`:
   ```
   [Unit]
   Description=Run Uptime Kuma Ping Pusher every minute

   [Timer]
   OnCalendar=*:0/1
   AccuracySec=5s
   Persistent=true

   [Install]
   WantedBy=timers.target
   ```
3. Enable and start:
   ```
   sudo systemctl daemon-reload
   sudo systemctl enable --now kuma-ping.timer
   ```
4. View logs:
   ```
   journalctl -u ping2uptimekuma.service -n 200 -f
   ```

## Uptime Kuma setup (quick note)
- In Uptime Kuma, create a new monitor of type "Push".
- Copy the generated Push URL (the token is the secret).
- Paste that URL into `UPTIME_KUMA_URL` in the script.

## Troubleshooting
- DNS timeouts / intermittent `curl: (28) Resolving timed out`:
  - Consider forcing IPv4 (`-4`) in curl calls inside the script.
  - Check your resolvers: `cat /etc/resolv.conf`, `getent hosts your-kuma-domain`.
  - Increase `CURL_TIMEOUT` or adjust `CURL_RETRIES` depending on desired behavior.

- No logs or missing timestamps:
  - Ensure your cron line redirects stdout and stderr: `>> /var/log/ping2uptimekuma.log 2>&1`.
  - Verify the `log()` function is used for status messages.

- Permissions / paths:
  - Cron uses a minimal environment; set `PATH=` in the crontab line or use absolute paths.
  - Ensure the script is executable and owned by a suitable user.

- HTTP code not 2xx:
  - Verify the Push URL token and that the server is reachable from the host.
  - Check for proxies/firewalls interfering with outbound HTTPS.

## Security considerations
- Treat your Uptime Kuma Push URL as a secret; it authenticates the push.
- Avoid committing real tokens to public repositories.
- If you must publish an example, replace tokens with placeholders.
- Restrict permissions on the script if it contains secrets (`chmod 700` if needed).

## License
MIT. See `LICENSE` for details.

## Contributing
- Issues and PRs are welcome.
- Please include clear reproduction steps, logs (redacted), and environment details.

## Summary
- Install the Bash script, set your target and Kuma Push URL, and run it via cron or a systemd timer every minute.
- Logs include timestamps and HTTP status codes, with retries and safe URL encoding for reliable pushes.
- Use locking and log rotation for neat operations, and adjust network/DNS options if you see transient errors.
