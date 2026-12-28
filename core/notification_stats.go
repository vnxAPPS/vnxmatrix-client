package core

import (
	"github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
	"github.com/metacubex/mihomo/tunnel/statistic"
)

type NotificationStats struct {
	Up   int64  `json:"up"`
	Down int64  `json:"down"`
	Node string `json:"node"`
}

func notificationStats(group string, onlyStatisticsProxy bool) NotificationStats {
	var up, down int64
	if onlyStatisticsProxy {
		up, down = notificationSpeed.sample()
	} else {
		up, down = statistic.DefaultManager.Now()
	}
	start, ok := tunnel.Proxies()[group]
	if !ok {
		start = allProxies()[group]
	}
	return NotificationStats{Up: up, Down: down, Node: leafOf(start)}
}

// Members, not a name lookup: a provider node named like a group misdirects one.
func leafOf(proxy constant.Proxy) string {
	if proxy == nil {
		return ""
	}
	seen := map[constant.Proxy]bool{}
	for !seen[proxy] {
		seen[proxy] = true
		picker, ok := adapterAs[pickableGroup](proxy)
		if !ok {
			break
		}
		next := memberNamed(picker, picker.Now())
		if next == nil {
			break
		}
		proxy = next
	}
	return proxy.Name()
}
