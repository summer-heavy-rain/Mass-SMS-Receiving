"""
Union OA 4G SMS Gateway - USB 零流量兜底转发桥接脚本 (Windows / Linux / 树莓派通用)

适用场景：
  如果某张保号手机卡没有开通任何流量包，把 4 路开发板的 Type-C 插到公司电脑或树莓派上运行本脚本。
  脚本会自动监听所有 Air780EP 虚拟串口输出的 `USB_SMS_EVENT|{json}`，并通过公司局域网转发到 OA 后端！

依赖安装：
  pip install pyserial
"""

from __future__ import annotations

import json
import threading
import time
import urllib.error
import urllib.request

import serial
import serial.tools.list_ports

API_BASE = "https://api.union-youlian.com/api/sms-receiver"
PREFIX = "USB_SMS_EVENT|"


def post_json(path: str, device_key: str, payload: dict) -> None:
    url = f"{API_BASE}{path}"
    data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
        method="POST",
        headers={
            "Content-Type": "application/json",
            "X-Sms-Token": device_key,
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            print(f"[OK] {path} -> HTTP {resp.status} {resp.read().decode('utf-8', 'ignore')}")
    except urllib.error.URLError as exc:
        print(f"[ERR] {path} 推送失败: {exc}")


def watch_port(port_name: str) -> None:
    print(f"[START] 监听串口: {port_name}")
    while True:
        try:
            with serial.Serial(port_name, baudrate=115200, timeout=1) as ser:
                while True:
                    raw = ser.readline()
                    if not raw:
                        continue
                    line = raw.decode("utf-8", errors="ignore").strip()
                    idx = line.find(PREFIX)
                    if idx == -1:
                        continue
                    try:
                        evt = json.loads(line[idx + len(PREFIX) :])
                    except json.JSONDecodeError:
                        continue

                    device_key = str(evt.get("device_key") or "").strip()
                    event_type = evt.get("event")
                    payload = evt.get("payload") or {}
                    if not device_key or device_key == "REPLACE_WITH_YOUR_OA_DEVICE_KEY":
                        print(f"[WARN] {port_name} 未配置有效 device_key，跳过")
                        continue

                    if event_type == "sms":
                        post_json("/webhook", device_key, payload)
                    elif event_type == "heartbeat":
                        post_json("/heartbeat", device_key, payload)
        except Exception as exc:
            print(f"[WARN] 串口 {port_name} 断开或异常 ({exc})，5 秒后重连...")
            time.sleep(5)


def main() -> None:
    ports = [p.device for p in serial.tools.list_ports.comports()]
    if not ports:
        print("未检测到任何 USB 串口，请确认 4 路开发板 Type-C 已插入并已安装合宙 USB 驱动。")
        return

    print(f"发现 {len(ports)} 个串口: {ports}")
    threads = []
    for p in ports:
        t = threading.Thread(target=watch_port, args=(p,), daemon=True)
        t.start()
        threads.append(t)

    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        print("\n已停止 USB 兜底转发服务。")


if __name__ == "__main__":
    main()
