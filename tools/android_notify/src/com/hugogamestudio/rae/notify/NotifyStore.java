package com.hugogamestudio.rae.notify;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.Iterator;

/** Agendamentos guardados em SharedPreferences ("rae_notify") + alarmes do AlarmManager. */
final class NotifyStore {
	static final String TAG = "RAENotify";
	static final String PREFS = "rae_notify";
	/** Depois de reiniciar o aparelho, avisos com mais de 6 h de atraso são descartados (sem enxurrada). */
	static final long STALE_MS = 6L * 3600L * 1000L;

	private NotifyStore() {}

	static SharedPreferences prefs(Context c) {
		return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
	}

	static void put(Context c, JSONObject o) throws Exception {
		prefs(c).edit().putString("n_" + o.getInt("id"), o.toString()).apply();
	}

	static JSONObject get(Context c, int id) {
		try {
			String s = prefs(c).getString("n_" + id, null);
			return s == null ? null : new JSONObject(s);
		} catch (Throwable t) {
			return null;
		}
	}

	static void remove(Context c, int id) {
		prefs(c).edit().remove("n_" + id).apply();
	}

	static JSONArray all(Context c) {
		JSONArray out = new JSONArray();
		for (String k : prefs(c).getAll().keySet()) {
			if (!k.startsWith("n_")) continue;
			try {
				out.put(new JSONObject(prefs(c).getString(k, "{}")));
			} catch (Throwable ignored) {
			}
		}
		return out;
	}

	static PendingIntent alarmIntent(Context c, int id) {
		Intent i = new Intent(c, NotifyReceiver.class);
		i.setAction(NotifyReceiver.ACTION_FIRE);
		i.putExtra(NotifyReceiver.EXTRA_ID, id);
		int flags = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0);
		return PendingIntent.getBroadcast(c, id, i, flags);
	}

	/** Alarme inexato que respeita a soneca (não pede SCHEDULE_EXACT_ALARM). */
	static void arm(Context c, JSONObject o) throws Exception {
		AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
		long at = Math.max(o.getLong("at"), System.currentTimeMillis() + 1000L);
		PendingIntent pi = alarmIntent(c, o.getInt("id"));
		if (Build.VERSION.SDK_INT >= 23) am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
		else am.set(AlarmManager.RTC_WAKEUP, at, pi);
	}

	static void cancel(Context c, int id) {
		try {
			AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
			am.cancel(alarmIntent(c, id));
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "cancel alarm", t);
		}
		remove(c, id);
	}

	static void cancelAll(Context c) {
		JSONArray a = all(c);
		for (int i = 0; i < a.length(); i++) {
			try {
				cancel(c, a.getJSONObject(i).getInt("id"));
			} catch (Throwable ignored) {
			}
		}
	}

	/** Depois de reiniciar/atualizar: rearma os futuros e descarta os muito atrasados. */
	static void rearmAll(Context c) {
		long now = System.currentTimeMillis();
		JSONArray a = all(c);
		for (int i = 0; i < a.length(); i++) {
			try {
				JSONObject o = a.getJSONObject(i);
				if (o.getLong("at") < now - STALE_MS) remove(c, o.getInt("id"));
				else arm(c, o);
			} catch (Throwable t) {
				Log.w(NotifyStore.TAG, "rearm", t);
			}
		}
	}
}
