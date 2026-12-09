-- Union OA 4G SMS Gateway (Air780EP LuatOS) 单卡配置文件
-- 在企业 OA「验证码接收 -> 转发手机管理」新增号卡后，复制对应的 device_key 填入下方即可

return {
    -- OA 线上接码后端基地址（与 iPhone 快捷指令共用同一套接口）
    API_BASE = "https://api.union-youlian.com/api/sms-receiver",

    -- 【必填】该卡在 OA 后台对应的专属凭证（X-Sms-Token）
    DEVICE_KEY = "REPLACE_WITH_YOUR_OA_DEVICE_KEY",

    -- 通道标识（方便串口日志排查，例如 CH1 / CH2 / CH3 / CH4）
    SLOT_NAME = "CH1",

    -- 心跳上报周期（秒），默认 5 分钟一次，极省流量（每次 < 500 字节）
    HEARTBEAT_INTERVAL_SEC = 300,

    -- HTTPS 推送失败重试次数
    MAX_RETRY = 3,

    -- 是否同时通过 USB 虚拟串口输出结构化事件（供无流量保号卡走 usb_bridge.py 兜底）
    ENABLE_USB_FALLBACK = true,
}
