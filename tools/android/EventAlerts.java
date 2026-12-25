package com.wesleyjso.orclane;

import android.Manifest;
import android.app.Activity;
import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.util.Log;

import com.godot.game.app.R;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Notifications the phone shows by itself when an event starts: no server, no push service.
 * game/scripts/alerts.gd calls the public static methods through JavaClassWrapper and hands over
 * the plan, a JSON list of {at, until, title, text} (times in ms of the phone's clock).
 * Copied into the Gradle build by tools/install_event_alerts.py.
 */
public class EventAlerts extends BroadcastReceiver {
	private static final String TAG = "EventAlerts";
	private static final String ACTION = "com.wesleyjso.orclane.EVENT_ALERT";
	private static final String CHANNEL = "events";
	private static final int NOTIFICATION_ID = 1;
	private static final int MAX = 8;   // alarms kept at most
	private static final long WINDOW_MS = 10 * 60 * 1000;   // the shortest window Android accepts

	private static volatile boolean inFront = false;   // the game is on screen: it shows the event itself

	/** Replaces every alarm with the ones of this plan. An empty list turns the alerts off. */
	public static void plan(Context c, String json, String channelName) {
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			manager(c).createNotificationChannel(new NotificationChannel(CHANNEL, channelName, NotificationManager.IMPORTANCE_DEFAULT));
		}
		prefs(c).edit().putString("plan", json).apply();
		setAlarms(c);
	}

	public static void setInFront(Context c, boolean on) {
		inFront = on;
		if (on) {
			manager(c).cancel(NOTIFICATION_ID);
		}
	}

	public static boolean allowed(Context c) {
		return manager(c).areNotificationsEnabled();
	}

	/** True if Android would still show its permission question (13+, and not refused for good). */
	public static boolean canAsk(Activity a, boolean askedBefore) {
		return Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
				&& (!askedBefore || a.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS));
	}

	/** The phone's own notification settings for this game. */
	public static void openSettings(Activity a) {
		Intent i;
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			i = new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, a.getPackageName());
		} else {
			i = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + a.getPackageName()));
		}
		a.startActivity(i);
	}

	/** An alarm went off, or the phone restarted or the game was updated (both can lose the alarms). */
	@Override
	public void onReceive(Context c, Intent intent) {
		showDue(c);
		if (!ACTION.equals(intent.getAction())) {
			setAlarms(c);
		}
	}

	private static void showDue(Context c) {
		long now = System.currentTimeMillis();
		long shown = prefs(c).getLong("shown", 0);   // each event has two alarms: only the first one shows
		JSONArray plan = saved(c);
		for (int i = 0; i < plan.length(); i++) {
			JSONObject e = plan.optJSONObject(i);
			long at = e.optLong("at");
			long until = e.optLong("until");
			if (at > now || until <= now || at <= shown) {
				continue;
			}
			prefs(c).edit().putLong("shown", at).apply();
			if (!inFront && allowed(c)) {
				show(c, e.optString("title"), e.optString("text"), until - now);
			}
		}
	}

	private static void show(Context c, String title, String text, long leftMs) {
		Intent open = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
		Notification.Builder b = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
				? new Notification.Builder(c, CHANNEL).setTimeoutAfter(leftMs)   // gone when the event ends
				: new Notification.Builder(c);
		b.setSmallIcon(R.drawable.ic_event_alert)
				.setColor(0xFFD9A441)
				.setContentTitle(title)
				.setContentText(text)
				.setStyle(new Notification.BigTextStyle().bigText(text))
				.setAutoCancel(true)
				.setContentIntent(PendingIntent.getActivity(c, 0, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
		manager(c).notify(NOTIFICATION_ID, b.build());
	}

	/**
	 * Two inexact alarms per event (exact ones need a permission that Google Play keeps for clocks
	 * and calendars): one within 10 minutes while the phone is in use, one that also wakes a
	 * sleeping phone but may come up to an hour late.
	 */
	private static void setAlarms(Context c) {
		AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
		JSONArray plan = saved(c);
		long now = System.currentTimeMillis();
		for (int i = 0; i < MAX; i++) {
			PendingIntent awake = alarm(c, 2 * i);
			PendingIntent asleep = alarm(c, 2 * i + 1);
			am.cancel(awake);
			am.cancel(asleep);
			long at = i < plan.length() ? plan.optJSONObject(i).optLong("at") : 0;
			if (at > now) {
				am.setWindow(AlarmManager.RTC_WAKEUP, at, WINDOW_MS, awake);
				am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, asleep);
			}
		}
	}

	private static PendingIntent alarm(Context c, int code) {
		Intent i = new Intent(c, EventAlerts.class).setAction(ACTION);
		return PendingIntent.getBroadcast(c, code, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
	}

	private static JSONArray saved(Context c) {
		try {
			return new JSONArray(prefs(c).getString("plan", "[]"));
		} catch (JSONException e) {
			Log.w(TAG, "bad plan", e);
			return new JSONArray();
		}
	}

	private static SharedPreferences prefs(Context c) {
		return c.getSharedPreferences("event_alerts", Context.MODE_PRIVATE);
	}

	private static NotificationManager manager(Context c) {
		return (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
	}
}
