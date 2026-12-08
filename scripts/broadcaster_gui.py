import sys
import os
import json
import time
import threading
import urllib.request
import urllib.error
import tkinter as tk
from tkinter import messagebox
from tkinter import ttk
import jwt

# Canonical Supabase & Firebase Service Account Configuration
SUPABASE_URL = "https://mwwjuibehscukzueykjc.supabase.co"
SUPABASE_ANON_KEY = "sb_publishable_04veCw-az3gqv23ZD_tUbA_8MKS_lzS"

SERVICE_ACCOUNT = {
  "type": "service_account",
  "project_id": "tkmingle-23f31",
  "private_key_id": "070633f479aaf259e0448f65a986c46a07d65ece",
  "private_key": "-----BEGIN PRIVATE KEY-----\nMIIEvAIBADANBgkqhkiG9w0BAQEFAASCBKYwggSiAgEAAoIBAQDFKJl5tlDz/ZNu\njXcXbg83YIS8xBKt1ddDJDS33RAjuiMajbJZLxktVKICt/L7AYtbsxMyZM1Q7cHb\nrM+XC5MajP0QKTpoAMyAaCpyVgdSlGOMmUdYql6HWi+u3k2S7YaM/VTMrUiu5G/L\n/D7b33j2q+CD7u3vRjRFpF2QR4K9cHtGBha4oGPTrLgfEXoYC/oMQzGR4PCzzcO5\nVd8UepHY6S9dZ7yLcape6Ks1U8kT2SDM+nijH3PcmnXRQKzQAb+IaTjg+p08kO3v\nTH76o9+Towp4qgtVNDGVqHlCZScG73P+mDzlgIzHxysyhVbeRW4XLmi9Ww+1fmpA\nqQg7RJdrAgMBAAECggEADrRPogK6zeplzQh9pICKX6ccr0FxDTMA2i/rQ01C+g8q\nCr3Hr/Fxz24w+Rfuu3wVgId+ETObFoPtAe0aZxmvZSW1GA1Nya+e5kgekPwhPAOi\nMGccKZznQ5wH02Meu6xobRUrIRV0HCB1xWvGOmV+jZMrFwaXtfvxQ8Jq/KrrXCUp\nIYT3m/3JE4i6XxE++rpFs8Nq4Fn4a3fa20uvV/+tSdQNbuJa05hF0zNqJE8T8Vba\nwXuZ45Q0SvPfAvOgagCSbx0ZBh/W2dDh4deNnvYOdNoArquLRDzx3FqNN8J05gKq\nCt6fKjBoHdbeZmktV47O9LfYZpmOYZm+WEmSntekLQKBgQDhW/W0p86VN5DFyqCY\nxSPAEuK9dOjhZNGcaUImbUr0m4y66c0idtX529i31/KZAnJ2EKr0/4I8Lws2NvGD\na/0l+y4OyvH4n8djgOa3tH4nruUagfjXEaf4p6Na08AZ+vyaKW/9jYZVXDwxntx1\n3Ejgd+ojs5q2gbOuuKIIiW+ZDwKBgQDf9xC3fczETSfMCXo+fdUqaH4gGTBFJPu8\nKcntKrLKKN+YxuQkiUtZvJ5ZUX8ZH5Q+4L6vztYGW9ZbqKlVCdi0R4S1hdFalMDB\n79q3VXUs6aZd6nErna7EZ/QVpKJYantsrnYDgafHnyIJs84c7gqQEtnj0wfQpxJF\nVkIMMwKD5QKBgBZEzAbJ/jPohbnFyBDQijPUqesmvkxndf8Kt6qsahe5tzJRICAj\ntgk2nDeucx6Di2P3Sa1kAi6IR4dX7o2aAi3aoDZ9/2MeBsniVuoYP88UDTeNWFWI\nPRzpE89J1VW743IoXhSkA34z2w7cL9TFq73im5RjjwoxztuZCwnk6s4pAoGAYN9h\nyKxONJ5W12dGC9+ro0M9Qq8CdPXxOMsufzoXyV9yj4d/yNnl0LPIHkQk4H4LRkM5\n15t0cZ2pk03ZqGGw7RF+MnHmQvLSiVAw31nEbB/ICRlNyBrVLDj2l6H1Yp70Meco\nPo4HP03ykBXI0jSYNwcgXe26lKKfQYR03wf1T40CgYA0SVIi3b7FrZXDZzvucMVY\nNgLXBywlNhTocWYxHm8s/1h3SjPyaEZgQhWTM7SV2m1yjp70X4ugXcRKOBDuXczF\nHp1g4uyzEyU3jyQLI8O00qsZF6OEFj5Cx1dqXUFV46mArMhHy75FmOzvNOO+7LaD\nIR+v9jfUmjFg9zMhk1fhDg==\n-----END PRIVATE KEY-----\n",
  "client_email": "firebase-adminsdk-fbsvc@tkmingle-23f31.iam.gserviceaccount.com"
}


def get_google_access_token():
    """Generates Google OAuth2 Access Token for Firebase Messaging via JWT."""
    now = int(time.time())
    payload = {
        "iss": SERVICE_ACCOUNT["client_email"],
        "scope": "https://www.googleapis.com/auth/firebase.messaging",
        "aud": "https://oauth2.googleapis.com/token",
        "exp": now + 3600,
        "iat": now,
    }
    encoded_jwt = jwt.encode(payload, SERVICE_ACCOUNT["private_key"], algorithm="RS256")
    post_data = urllib.parse.urlencode({
        "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
        "assertion": encoded_jwt
    }).encode("utf-8")

    req = urllib.request.Request(
        "https://oauth2.googleapis.com/token",
        data=post_data,
        headers={"Content-Type": "application/x-www-form-urlencoded"}
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        data = json.loads(resp.read().decode("utf-8"))
        return data["access_token"]


def fetch_device_tokens():
    """Queries active device tokens registered in Supabase."""
    url = f"{SUPABASE_URL}/rest/v1/rpc/get_active_device_tokens"
    req = urllib.request.Request(
        url,
        data=b"{}",
        headers={
            "apikey": SUPABASE_ANON_KEY,
            "Authorization": f"Bearer {SUPABASE_ANON_KEY}",
            "Content-Type": "application/json"
        }
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        return json.loads(resp.read().decode("utf-8"))


def insert_inapp_broadcast(title, body, payload_ref="v2.5.0"):
    """Inserts in-app notifications for all registered students."""
    url = f"{SUPABASE_URL}/rest/v1/rpc/broadcast_campus_notification"
    post_data = json.dumps({
        "p_title": title,
        "p_body": body,
        "p_type": "admin_notice",
        "p_reference_id": payload_ref
    }).encode("utf-8")

    req = urllib.request.Request(
        url,
        data=post_data,
        headers={
            "apikey": SUPABASE_ANON_KEY,
            "Authorization": f"Bearer {SUPABASE_ANON_KEY}",
            "Content-Type": "application/json"
        }
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        return json.loads(resp.read().decode("utf-8"))


def send_fcm_message(access_token, token, title, body, payload_ref):
    """Sends single high-priority push notification via FCM v1 HTTP API."""
    url = f"https://fcm.googleapis.com/v1/projects/{SERVICE_ACCOUNT['project_id']}/messages:send"
    message_payload = {
        "message": {
            "token": token,
            "notification": {
                "title": title,
                "body": body
            },
            "data": {
                "type": "admin_notice",
                "reference_id": str(payload_ref)
            },
            "android": {
                "priority": "high",
                "notification": {
                    "channel_id": "tkmingle_alerts",
                    "icon": "ic_launcher",
                    "color": "#8875FF",
                    "default_sound": True,
                    "default_vibrate_timings": True
                }
            }
        }
    }
    data = json.dumps(message_payload).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
        headers={
            "Authorization": f"Bearer {access_token}",
            "Content-Type": "application/json"
        }
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return resp.status == 200
    except Exception:
        return False


class TKMingleBroadcasterApp:
    def __init__(self, root):
        self.root = root
        self.root.title("TKMingle Campus Broadcaster")
        self.root.geometry("680x760")
        self.root.minsize(600, 680)
        self.root.configure(bg="#0A1026")

        # Styling
        self.bg_color = "#0A1026"
        self.card_color = "#141A32"
        self.accent_purple = "#8875FF"
        self.accent_teal = "#50D6C2"
        self.text_white = "#F6F5FF"
        self.text_muted = "#A5A9BC"
        self.btn_bg = "#1E2648"
        self.btn_active = "#2D3768"

        self._init_templates()
        self._build_ui()

    def _init_templates(self):
        self.templates = {
            "⚠️ Under Maintenance (Glitches Expected)": {
                "title": "⚠️ Under Maintenance — Possible Glitches",
                "body": "TKMingle is currently undergoing system maintenance. You may experience temporary glitches or slow responses. Thank you for your patience!",
                "ref": "maintenance"
            },
            "🛠️ Database Maintenance": {
                "title": "🛠️ Database Maintenance in Progress",
                "body": "We are performing routine database maintenance and optimizations. Some features or data sync might be temporarily unavailable.",
                "ref": "db_maintenance"
            },
            "📲 App Updation (Glitches Possible)": {
                "title": "📲 App Updation in Progress — May Observe Glitches",
                "body": "We are actively deploying an app update. You may observe occasional glitches or restarts during this period. Please update to the latest build once available!",
                "ref": "app_update"
            },
            "🚀 App Update Release (v2.5.5 Stable)": {
                "title": "🚀 TKMingle v2.5.5 Stable is Live!",
                "body": "A new major update is ready! Tap to update and experience the clean campus layout & latest fixes.",
                "ref": "v2.5.5"
            },
            "☕ Campus Tea Notice": {
                "title": "☕ New Campus Whispers on TKMingle!",
                "body": "Fresh campus tea and lecture quotes just dropped. Check it out now!",
                "ref": "tea_feed"
            },
            "📢 General Announcement": {
                "title": "📢 TKMCE Campus Announcement",
                "body": "Important campus update from TKMingle administration.",
                "ref": "announcement"
            }
        }

    def _build_ui(self):
        # Header Frame
        header = tk.Frame(self.root, bg=self.card_color, padx=20, pady=14)
        header.pack(fill="x")

        title_lbl = tk.Label(
            header,
            text="📢 TKMingle Campus Broadcaster",
            font=("Segoe UI", 16, "bold"),
            fg=self.text_white,
            bg=self.card_color
        )
        title_lbl.pack(anchor="w")

        sub_lbl = tk.Label(
            header,
            text="Send push notifications and text alerts to all registered TKMCE campus devices.",
            font=("Segoe UI", 9),
            fg=self.text_muted,
            bg=self.card_color
        )
        sub_lbl.pack(anchor="w", pady=(2, 0))

        # Main Body
        body = tk.Frame(self.root, bg=self.bg_color, padx=20, pady=12)
        body.pack(fill="both", expand=True)

        # Template Selection Section
        tk.Label(
            body,
            text="NOTIFICATION TEMPLATE / PRESET (SELECT TO AUTO-FILL)",
            font=("Segoe UI", 9, "bold"),
            fg=self.accent_purple,
            bg=self.bg_color
        ).pack(anchor="w", pady=(0, 4))

        template_frame = tk.Frame(body, bg=self.bg_color)
        template_frame.pack(fill="x", pady=(0, 6))

        self.combo_var = tk.StringVar(value="⚠️ Under Maintenance (Glitches Expected)")
        self.combo_template = ttk.Combobox(
            template_frame,
            textvariable=self.combo_var,
            values=list(self.templates.keys()),
            state="readonly",
            font=("Segoe UI", 10)
        )
        self.combo_template.pack(side="left", fill="x", expand=True, ipady=3, padx=(0, 8))
        self.combo_template.bind("<<ComboboxSelected>>", lambda e: self.apply_template(self.combo_var.get()))

        apply_btn = tk.Button(
            template_frame,
            text="Apply Template",
            font=("Segoe UI", 9, "bold"),
            bg=self.btn_bg,
            fg=self.accent_teal,
            activebackground=self.btn_active,
            relief="flat",
            padx=10,
            pady=3,
            cursor="hand2",
            command=lambda: self.apply_template(self.combo_var.get())
        )
        apply_btn.pack(side="right")

        # Quick Preset Buttons
        btn_style = {
            "font": ("Segoe UI", 8),
            "bg": self.btn_bg,
            "fg": self.text_white,
            "relief": "flat",
            "activebackground": self.accent_purple,
            "padx": 6,
            "pady": 2,
            "cursor": "hand2"
        }

        # Row 1: Maintenance & Glitch templates requested
        row1 = tk.Frame(body, bg=self.bg_color)
        row1.pack(fill="x", pady=(0, 3))
        tk.Label(
            row1,
            text="Maintenance:",
            font=("Segoe UI", 8, "bold"),
            fg=self.text_muted,
            bg=self.bg_color
        ).pack(side="left", padx=(0, 6))

        tk.Button(
            row1,
            text="⚠️ 1. Under Maintenance",
            command=lambda: self.apply_template("⚠️ Under Maintenance (Glitches Expected)"),
            **btn_style
        ).pack(side="left", padx=2)

        tk.Button(
            row1,
            text="🛠️ 2. DB Maintenance",
            command=lambda: self.apply_template("🛠️ Database Maintenance"),
            **btn_style
        ).pack(side="left", padx=2)

        tk.Button(
            row1,
            text="📲 3. App Updation",
            command=lambda: self.apply_template("📲 App Updation (Glitches Possible)"),
            **btn_style
        ).pack(side="left", padx=2)

        # Row 2: Release & Campus alerts
        row2 = tk.Frame(body, bg=self.bg_color)
        row2.pack(fill="x", pady=(0, 10))
        tk.Label(
            row2,
            text="Announce:     ",
            font=("Segoe UI", 8, "bold"),
            fg=self.text_muted,
            bg=self.bg_color
        ).pack(side="left", padx=(0, 6))

        tk.Button(
            row2,
            text="🚀 v2.5.5 Release",
            command=lambda: self.apply_template("🚀 App Update Release (v2.5.5 Stable)"),
            **btn_style
        ).pack(side="left", padx=2)

        tk.Button(
            row2,
            text="☕ Campus Tea",
            command=lambda: self.apply_template("☕ Campus Tea Notice"),
            **btn_style
        ).pack(side="left", padx=2)

        tk.Button(
            row2,
            text="📢 General Alert",
            command=lambda: self.apply_template("📢 General Announcement"),
            **btn_style
        ).pack(side="left", padx=2)

        # Title Input
        tk.Label(
            body,
            text="NOTIFICATION TITLE *",
            font=("Segoe UI", 9, "bold"),
            fg=self.accent_purple,
            bg=self.bg_color
        ).pack(anchor="w", pady=(0, 3))

        self.title_entry = tk.Entry(
            body,
            font=("Segoe UI", 10),
            bg=self.card_color,
            fg=self.text_white,
            insertbackground=self.text_white,
            relief="flat",
            highlightthickness=1,
            highlightbackground="#303451",
            highlightcolor=self.accent_purple
        )
        self.title_entry.pack(fill="x", ipady=6, pady=(0, 10))

        # Message Body Input
        tk.Label(
            body,
            text="NOTIFICATION MESSAGE / TEXT *",
            font=("Segoe UI", 9, "bold"),
            fg=self.accent_purple,
            bg=self.bg_color
        ).pack(anchor="w", pady=(0, 3))

        self.body_text = tk.Text(
            body,
            font=("Segoe UI", 10),
            bg=self.card_color,
            fg=self.text_white,
            insertbackground=self.text_white,
            height=3,
            relief="flat",
            highlightthickness=1,
            highlightbackground="#303451",
            highlightcolor=self.accent_purple
        )
        self.body_text.pack(fill="x", pady=(0, 10))

        # Reference Link / ID (Optional)
        tk.Label(
            body,
            text="REFERENCE ID / TARGET (Optional)",
            font=("Segoe UI", 9, "bold"),
            fg=self.text_muted,
            bg=self.bg_color
        ).pack(anchor="w", pady=(0, 3))

        self.ref_entry = tk.Entry(
            body,
            font=("Segoe UI", 10),
            bg=self.card_color,
            fg=self.text_white,
            insertbackground=self.text_white,
            relief="flat",
            highlightthickness=1,
            highlightbackground="#303451",
            highlightcolor=self.accent_teal
        )
        self.ref_entry.pack(fill="x", ipady=5, pady=(0, 12))

        # Populate initial template
        self.apply_template("⚠️ Under Maintenance (Glitches Expected)", log=False)

        # Dispatch Action Button
        self.send_btn = tk.Button(
            body,
            text="🚀 DISPATCH PUSH NOTIFICATION TO EVERYONE",
            font=("Segoe UI", 11, "bold"),
            bg=self.accent_purple,
            fg="white",
            activebackground="#725FEB",
            relief="flat",
            pady=8,
            cursor="hand2",
            command=self._start_broadcast
        )
        self.send_btn.pack(fill="x", pady=(0, 12))

        # Status & Activity Log
        tk.Label(
            body,
            text="BROADCAST ACTIVITY LOG",
            font=("Segoe UI", 9, "bold"),
            fg=self.accent_teal,
            bg=self.bg_color
        ).pack(anchor="w", pady=(0, 3))

        self.log_box = tk.Text(
            body,
            font=("Consolas", 9),
            bg="#0D132A",
            fg="#50D6C2",
            height=8,
            relief="flat",
            highlightthickness=1,
            highlightbackground="#232946"
        )
        self.log_box.pack(fill="both", expand=True)
        self._log("Ready. Select a template above or customize your message, then click Dispatch.")

    def apply_template(self, key, log=True):
        tpl = self.templates.get(key)
        if not tpl:
            return
        self.title_entry.delete(0, tk.END)
        self.title_entry.insert(0, tpl["title"])
        self.body_text.delete("1.0", tk.END)
        self.body_text.insert("1.0", tpl["body"])
        self.ref_entry.delete(0, tk.END)
        self.ref_entry.insert(0, tpl["ref"])
        if hasattr(self, "combo_var"):
            self.combo_var.set(key)
        if log:
            self._log(f"Applied template: {key}")

    def _preset_update(self):
        self.apply_template("🚀 App Update Release (v2.5.5 Stable)")

    def _preset_tea(self):
        self.apply_template("☕ Campus Tea Notice")

    def _preset_alert(self):
        self.apply_template("📢 General Announcement")

    def _log(self, text):
        timestamp = time.strftime("%H:%M:%S")
        self.log_box.insert(tk.END, f"[{timestamp}] {text}\n")
        self.log_box.see(tk.END)

    def _start_broadcast(self):
        title = self.title_entry.get().strip()
        body = self.body_text.get("1.0", tk.END).strip()
        ref = self.ref_entry.get().strip() or "general"

        if not title or not body:
            messagebox.showwarning("Validation Error", "Please enter both Title and Message.")
            return

        confirm = messagebox.askyesno(
            "Confirm Broadcast",
            f"Are you sure you want to send this push notification to ALL registered TKMCE campus devices?\n\nTitle: {title}\nMessage: {body}"
        )
        if not confirm:
            return

        self.send_btn.config(state="disabled", text="⏳ Dispatching Broadcast...", bg="#555")
        threading.Thread(target=self._execute_broadcast, args=(title, body, ref), daemon=True).start()

    def _execute_broadcast(self, title, body, ref):
        try:
            self._log("Authenticating with Google Cloud / Firebase...")
            token = get_google_access_token()
            self._log("Google OAuth2 Access Token successfully minted.")

            self._log("Inserting in-app notifications for all campus students...")
            inapp_count = insert_inapp_broadcast(title, body, ref)
            self._log(f"In-app notifications inserted for {inapp_count} student profiles.")

            self._log("Fetching active device tokens from Supabase...")
            raw_devices = fetch_device_tokens()
            seen_tokens = set()
            devices = []
            for dev in raw_devices:
                dt = (dev.get("device_token") or "").strip()
                if not dt or dt in seen_tokens:
                    continue
                seen_tokens.add(dt)
                devices.append({"device_token": dt, **dev})

            total_devices = len(devices)
            self._log(f"Found {total_devices} unique active mobile device tokens.")

            success_count = 0
            fail_count = 0

            for i, dev in enumerate(devices, 1):
                device_token = dev.get("device_token")
                if not device_token:
                    continue
                ok = send_fcm_message(token, device_token, title, body, ref)
                if ok:
                    success_count += 1
                else:
                    fail_count += 1

                if i % 10 == 0 or i == total_devices:
                    self._log(f"Progress: Sent {i}/{total_devices} (Success: {success_count}, Failed: {fail_count})")

            self._log("=" * 45)
            self._log(f"🎉 BROADCAST COMPLETE!")
            self._log(f"• In-app notifications: {inapp_count} students")
            self._log(f"• Push notifications: {success_count} devices successfully reached")
            if fail_count > 0:
                self._log(f"• Inactive/uninstalled tokens: {fail_count}")

            messagebox.showinfo(
                "Broadcast Sent Successfully",
                f"Push Notification Delivered!\n\n• {success_count} mobile devices received push notification.\n• {inapp_count} student profiles received in-app alert."
            )

        except Exception as e:
            self._log(f"ERROR: {str(e)}")
            messagebox.showerror("Broadcast Error", f"An error occurred while dispatching:\n{str(e)}")

        finally:
            self.send_btn.config(
                state="normal",
                text="🚀 DISPATCH PUSH NOTIFICATION TO EVERYONE",
                bg=self.accent_purple
            )


if __name__ == "__main__":
    root = tk.Tk()
    app = TKMingleBroadcasterApp(root)
    root.mainloop()
