package core

import (
	"testing"
	"time"
)

func TestLeafOfFollowsNestedPicksToTheProxy(t *testing.T) {
	inner := selectorOver(t, "Auto", namedProxy("Sweden"), namedProxy("Finland"))
	outer := selectorOver(t, "Proxy", inner, namedProxy("Spare"))

	if got := leafOf(outer); got != "Sweden" {
		t.Fatalf("leafOf(Proxy) = %q, want the proxy both picks lead to", got)
	}
}

func TestLeafOfNamesNothingForAMissingGroup(t *testing.T) {
	if got := leafOf(nil); got != "" {
		t.Fatalf("leafOf(nil) = %q, want empty", got)
	}
}

func TestLeafOfReturnsAProxyNamedDirectly(t *testing.T) {
	if got := leafOf(namedProxy("Sweden")); got != "Sweden" {
		t.Fatalf("leafOf(Sweden) = %q, want the proxy itself", got)
	}
}

func TestNotificationRateKeepsItsOwnBaseline(t *testing.T) {
	resetProxiedTraffic()
	t.Cleanup(resetProxiedTraffic)
	proxiedTrafficNow()
	notificationSpeed.sample()

	proxiedTraffic.add(0, 4096)
	time.Sleep(50 * time.Millisecond)
	if _, down := proxiedTrafficNow(); down <= 0 {
		t.Fatalf("the app's reader saw %d, want the bytes that moved", down)
	}
	if _, down := notificationSpeed.sample(); down <= 0 {
		t.Fatalf("the notification saw %d after the app read, want its own share", down)
	}
}

func TestNotificationRateReadsAPauseAsARestart(t *testing.T) {
	sampler := rateSampler{maxGap: 10 * time.Millisecond}
	resetProxiedTraffic()
	t.Cleanup(resetProxiedTraffic)
	sampler.sample()

	proxiedTraffic.add(0, 4096)
	time.Sleep(30 * time.Millisecond)
	if _, down := sampler.sample(); down != 0 {
		t.Fatalf("a sample after a pause read %d, want 0", down)
	}
}
