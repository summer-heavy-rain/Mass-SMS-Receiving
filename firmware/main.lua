-- Union OA 4G SMS Gateway v1.0 - Air780EP (LuatOS)
-- 功能：
--   1. 自动接收 4G VoLTE 短信并拼接长短信（LuatOS 原生支持 UTF-8）
--   2. 收到短信后 1 秒内通过自带 4G 流量 HTTPS POST 推送至企业 OA Webhook
--   3. 断网自动重试队列 + 5 分钟定时上报心跳（含 CSQ 信号强度与 ICCID）
--   4. 若该卡无流量套餐，自动通过 USB 虚拟串口吐出 USB_SMS_EVENT 供 usb_bridge.py 兜底转发

PROJECT = "union_sms_gw"
VERSION = "1.0.0"

_G.sys = require("sys")
require("sysplus")

local cfg = require("config")

-- 启用硬件看门狗，防止长期无人值守死机
if wdt then
    wdt.init(9000)
    sys.timerLoopStart(wdt.feed, 3000)
end

-- 启用长短信自动拼接（验证码短信常超过 70 字）
if sms and sms.autoLongSegment then
    sms.autoLongSegment(true)
end

-- 待发送队列，防止短时间连续来多条验证码时并发冲突
local sms_queue = {}

-- 向 USB 串口打印兜底事件（无流量卡插 Type-C 到电脑/树莓派即可被 usb_bridge.py 捕获）
local function emit_usb_fallback(event_type, payload_tbl)
    if not cfg.ENABLE_USB_FALLBACK then
        return
    end
    local envelope = {
        event = event_type,
        slot = cfg.SLOT_NAME,
        device_key = cfg.DEVICE_KEY,
        iccid = mobile and mobile.iccid() or "",
        payload = payload_tbl,
    }
    local encoded = json.encode(envelope)
    if encoded then
        log.info("USB_BRIDGE", "USB_SMS_EVENT|" .. encoded)
    end
end

-- 发送 HTTPS POST 到企业 OA 后端
local function post_to_oa(path, body_tbl)
    if not cfg.DEVICE_KEY or cfg.DEVICE_KEY == "REPLACE_WITH_YOUR_OA_DEVICE_KEY" then
        log.error("OA", "请先在 config.lua 中填写 OA 分配的 DEVICE_KEY!")
        return false, "missing_device_key"
    end

    local url = cfg.API_BASE .. path
    local body_str = json.encode(body_tbl)
    local headers = {
        ["Content-Type"] = "application/json",
        ["X-Sms-Token"] = cfg.DEVICE_KEY,
    }

    local code, _, resp_body = http.request("POST", url, headers, body_str, { timeout = 10000 }).wait()
    if code == 200 then
        log.info("OA", "POST 成功", path, resp_body or "")
        return true, resp_body
    else
        log.warn("OA", "POST 失败", path, "HTTP状态码:", code, resp_body or "")
        return false, tostring(code)
    end
end

-- 短信接收回调（非阻塞入队）
sys.subscribe("SMS_INC", function(sender, content)
    log.info("SMS", "收到新短信", "发件人:", sender, "内容:", content)
    table.insert(sms_queue, {
        sender = sender or "",
        content = content or "",
        retries = 0,
    })
    sys.publish("OA_SMS_QUEUE_READY")
end)

-- 短信异步发送协程
sys.taskInit(function()
    while true do
        if #sms_queue == 0 then
            sys.waitUntil("OA_SMS_QUEUE_READY", 5000)
        end

        while #sms_queue > 0 do
            local item = table.remove(sms_queue, 1)
            local payload = {
                sender = item.sender,
                content = item.content,
            }

            local ok = false
            if socket.adapter(socket.LWIP_GP) then
                ok = post_to_oa("/webhook", payload)
            else
                log.warn("NET", "4G 数据通道未就绪，尝试等待后重试")
            end

            if not ok then
                if item.retries < cfg.MAX_RETRY then
                    item.retries = item.retries + 1
                    table.insert(sms_queue, item)
                    sys.wait(3000 * item.retries)
                else
                    -- 4G 流量发送彻底失败（例如无流量保号卡），走 USB 兜底通道吐出
                    log.error("OA", "4G 推送达最大重试次数，转交 USB 兜底通道")
                    emit_usb_fallback("sms", payload)
                end
            end
        end
    end
end)

-- 心跳与网络自愈协程
sys.taskInit(function()
    local offline_rounds = 0

    -- 等待 4G 驻网就绪（最多等 60 秒）
    sys.waitUntil("IP_READY", 60000)
    log.info("NET", "模组初始化完成", "ICCID:", mobile.iccid(), "IMEI:", mobile.imei(), "CSQ:", mobile.csq())

    while true do
        local csq = mobile.csq() or 0
        local rsrp = mobile.rsrp() or 0
        local hb_payload = {
            battery = "DC-12V",
            network = string.format("4G-Cat1-CSQ%d-RSRP%d", csq, rsrp),
        }

        if socket.adapter(socket.LWIP_GP) then
            local ok = post_to_oa("/heartbeat", hb_payload)
            if ok then
                offline_rounds = 0
            else
                offline_rounds = offline_rounds + 1
            end
        else
            offline_rounds = offline_rounds + 1
            emit_usb_fallback("heartbeat", hb_payload)
        end

        -- 连续 3 个心跳周期（15 分钟）完全无网，自动飞行模式重驻网
        if offline_rounds >= 3 then
            log.warn("NET", "连续掉网，执行飞行模式重注册...")
            mobile.flymode(0, true)
            sys.wait(5000)
            mobile.flymode(0, false)
            offline_rounds = 0
        end

        sys.wait(cfg.HEARTBEAT_INTERVAL_SEC * 1000)
    end
end)

sys.run()
