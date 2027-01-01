# Tailscale & Funnel Setup Guide (Windows)

This kit uses **Tailscale Funnel** to expose your local MCP server (`127.0.0.1:8000`) on a permanent, free HTTPS URL (`https://<your-pc>.<tailnet>.ts.net/mcp-<secret>`) with automatic Let's Encrypt TLS certificates and zero router port-forwarding.

---

## Step 1 — Install & Sign In to Tailscale

Install Tailscale on Windows 10/11:

```powershell
winget install --id Tailscale.Tailscale
```

Or download from [tailscale.com/download/windows](https://tailscale.com/download/windows).

1. Launch **Tailscale** from the Start Menu.
2. Click the Tailscale icon in the Windows system tray → **Log in**.
3. Sign in with your Google, GitHub, Microsoft, or email account (the free Personal plan includes Funnel).
4. Confirm the tray icon shows **Connected**.

---

## Step 2 — Enable MagicDNS & HTTPS Certificates

Open the [Tailscale Admin Console → DNS](https://login.tailscale.com/admin/dns):

1. **MagicDNS:** ensure **MagicDNS** is turned **On** (enabled by default on new tailnets).
2. **HTTPS Certificates:** scroll down to **HTTPS Certificates** and click **Enable HTTPS**.
   - Confirm the prompt (Tailscale automatically provisions Let's Encrypt TLS certs for your `.ts.net` domain).

---

## Step 3 — Allow Funnel in Access Controls (ACLs)

Tailscale requires explicit ACL permission before a machine can accept public Funnel traffic. Choose whichever method is easier:

### Option A — 1-Click Activation (Easiest, Recommended)

Run the following command once (or launch `Start-Local-MCP.cmd` later):

```powershell
tailscale funnel --bg 8000
```

If Funnel is not yet allowed on your tailnet, Tailscale prints a direct one-click URL in the terminal. Open that link in your browser and click **Enable Funnel** — Tailscale will automatically update your policy JSON safely. (Then run `tailscale funnel --https=443 off` if you aren't starting the bridge yet.)

### Option B — Manual Policy Edit (`JSON editor`)

1. Open [Tailscale Admin Console → Access controls](https://login.tailscale.com/admin/acls).
2. In the left sidebar under **Access controls**, click **`JSON editor`** *(the default **Policies** visual view does not display `nodeAttrs`)*.
3. Ensure your policy JSON contains a `"nodeAttrs"` block with `"funnel"` inside the top-level `{ ... }` (remember a trailing comma after the preceding top-level block):

```json
"nodeAttrs": [
  {
    "target": ["autogroup:member"],
    "attr": ["funnel"]
  }
]
```

4. Click **Save**.

> **Tip:** If you prefer stricter permissions, replace `"autogroup:member"` with your specific user email (e.g. `["you@example.com"]`) or a device tag.

---

## Step 4 — Using Tailscale Alongside Another VPN (Optional)

By default, Tailscale enables local DNS override (`--accept-dns=true`). If you use another VPN client (ClearVPN, WireGuard, Mullvad, NordVPN, etc.) on the same PC, disable Tailscale DNS override once so the two apps do not conflict (this setting persists across reboots and does **not** affect Tailscale Funnel):

- **Via PowerShell / Command Prompt** (run once):
  ```powershell
  tailscale set --accept-dns=false
  ```
  *(To re-enable later: `tailscale set --accept-dns=true`.)*
- **Or via the Windows system tray (no terminal):** right-click the **Tailscale** icon near the clock → **Preferences** → uncheck **Use Tailscale DNS settings**.

---

## Step 5 — Verify Everything Automatically

From the root of `local-mcp-agent-kit`, run the built-in setup verifier:

```powershell
.\Start-Local-MCP.cmd verify
```

You should see **`[PASS]`** for:
- `Tailscale connected (state: Running)`
- `MagicDNS enabled (<your-node>.<tailnet>.ts.net)`
- `Tailscale HTTPS Certificates enabled`
- `Tailscale Funnel capability enabled on this node`

---

## Useful Tailscale Commands & Troubleshooting

| Task | Command |
| :--- | :--- |
| Check Tailscale connection | `tailscale status` |
| Check active Funnel routes | `tailscale funnel status` |
| Disable Funnel on HTTPS 443 | `tailscale funnel --https=443 off` |
| Reset all Funnel routes | `tailscale funnel reset` |

### Common Issues

1. **`Tailscale is not ready (state: 'Stopped')`**
   - Open the Tailscale tray icon and click **Connect** (or run `tailscale up`).
2. **`Funnel is not enabled on your tailnet`**
   - Tailscale will print a one-click activation link in the terminal, or follow **Step 2 & Step 3** above.
3. **Browser / client returns `502 Bad Gateway`**
   - Funnel is active, but the local server on `127.0.0.1:8000` is stopped or timed out. Make sure `.\Start-Local-MCP.cmd install` has been run (local `supergateway` + backend packages are required) and `Start-Local-MCP.cmd` is running.
4. **Slow or intermittent timeouts on your own PC while testing**
   - Temporarily test with `tailscale status` and confirm another VPN is not blocking `*.ts.net`. Running `tailscale set --accept-dns=false` fixes most DNS conflicts.
