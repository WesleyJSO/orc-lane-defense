extends Node
## Autoload "Ads": one place for every ad. Prototype = stub (fake 2-second ad).
## The real AdMob backend goes in at launch, behind this same interface.

## Shows a rewarded ad for `placement`. on_done(rewarded: bool) is always called once.
func show_rewarded(placement: String, on_done: Callable) -> void:
	Analytics.event("ad_rewarded_shown", {"placement": placement})
	await get_tree().create_timer(2.0).timeout
	on_done.call(true)
