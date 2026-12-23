
    :local brokerName "EMQX"
    :local mqttTopic  "mikrotik/batunadua/info"
    :local siteName   "batunadua"
    :local ifList     {"1-S5";"2-44";"3-Billing";"4-Warnet"}

:local connected [/iot mqtt brokers get [find name=$brokerName ] connected]
:if ($connected = yes) do={

    # ---------- rate per interface ----------
    :local json ("{\"site\":\"" . $siteName . "\",\"timestamp\":\"" . \
        [/system clock get date] . " " . [/system clock get time] . "\",\"interfaces\":[")
    :local first true
    :foreach ifName in=$ifList do={
        :global mtRx 0
        :global mtTx 0
        :do {
            /interface monitor-traffic interface=$ifName once do={
                :set mtRx $"rx-bits-per-second"
                :set mtTx $"tx-bits-per-second"
            }
        } on-error={ :set mtRx 0; :set mtTx 0 }
        :if ($first = false) do={ :set json ($json . ",") }
        :set first false
        :set json ($json . "{\"name\":\"" . $ifName . \
            "\",\"rx_bps\":" . $mtRx . ",\"tx_bps\":" . $mtTx . "}")
        :delay 200ms
    }
    :set json ($json . "]")

    # ---------- status sistem ----------
    :local cpuLoad 0
    :do { :set cpuLoad [/system resource get cpu-load] } on-error={ :set cpuLoad 0 }

    :local memUsedPct 0
    :do {
        :local memFree  [/system resource get free-memory]
        :local memTotal [/system resource get total-memory]
        :if ($memTotal > 0) do={ :set memUsedPct ((($memTotal - $memFree) * 100) / $memTotal) }
    } on-error={ :set memUsedPct 0 }

    :local hotspotActive 0
    :do { :set hotspotActive [:len [/ip hotspot active find]] } on-error={ :set hotspotActive 0 }

    :local pppActive 0
    :do { :set pppActive [:len [/ppp active find]] } on-error={ :set pppActive 0 }

    :set json ($json . ",\"system\":{\"cpu_load\":" . $cpuLoad . \
        ",\"mem_used_pct\":" . $memUsedPct . \
        ",\"hotspot_active\":" . $hotspotActive . \
        ",\"ppp_active\":" . $pppActive . "}")

    :set json ($json . "}")

    :do {
        /iot mqtt publish broker=$brokerName topic=$mqttTopic message=$json
    } on-error={
        :log warning "mqtt-publish-info: gagal publish, cek koneksi ke broker $brokerName"
    }
}   
