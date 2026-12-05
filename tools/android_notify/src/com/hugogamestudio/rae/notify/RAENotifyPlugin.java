package com.hugogamestudio.rae.notify;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONObject;

import java.util.HashSet;
import java.util.Set;

/**
 * Notificações locais do Rumo ao Estrelato (v19.0).
 * Plugin Godot v2 carregado pelo registro de plugins a partir da meta-data do manifesto
 * ("org.godotengine.plugin.v2.RAENotify"). Usa só classes do Android e do Godot (sem AndroidX),
 * para nunca quebrar a abertura do jogo.
 *
 * Agenda com AlarmManager (alarme inexato que respeita o modo soneca: não precisa da permissão de
 * alarme exato), guarda os agendamentos em SharedPreferences para recuperar depois de reiniciar o
 * aparelho, cria os canais e pede POST_NOTIFICATIONS no Android 13+.
 */
public class RAENotifyPlugin extends GodotPlugin {
	static final String TAG = "RAENotify";
	static final int REQ_PERMISSION = 7301;
	private String launchTarget = "";

	public RAENotifyPlugin(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "RAENotify";
	}

	@Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> s = new HashSet<>();
		s.add(new SignalInfo("permission_result", Boolean.class));
		s.add(new SignalInfo("notification_opened", String.class));
		return s;
	}

	private Context ctx() {
		Activity a = getActivity();
		return a != null ? a.getApplicationContext() : null;
	}

	// ------------------------------------------------------------------ estado e permissão
	@UsedByGodot
	public int sdkInt() {
		return Build.VERSION.SDK_INT;
	}

	/** Notificações liberadas pelo sistema (permissão no 13+ e o interruptor do app). */
	@UsedByGodot
	public boolean areEnabled() {
		try {
			Context c = ctx();
			if (c == null) return false;
			if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED)
				return false;
			NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
			return Build.VERSION.SDK_INT < 24 || nm.areNotificationsEnabled();
		} catch (Throwable t) {
			Log.w(TAG, "areEnabled", t);
			return false;
		}
	}

	/** Pede POST_NOTIFICATIONS (Android 13+). Abaixo disso a permissão já vem concedida. */
	@UsedByGodot
	public void requestPermission() {
		final Activity a = getActivity();
		if (a == null) return;
		if (Build.VERSION.SDK_INT < 33) {
			emitSignal("permission_result", areEnabled());
			return;
		}
		// classe anônima (sem lambda): o conversor dx do SDK não traduz invokedynamic
		a.runOnUiThread(new Runnable() {
			@Override
			public void run() {
				try {
					a.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, REQ_PERMISSION);
				} catch (Throwable t) {
					Log.w(TAG, "requestPermission", t);
					emitSignal("permission_result", false);
				}
			}
		});
	}

	@Override
	public void onMainRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
		if (requestCode != REQ_PERMISSION) return;
		boolean ok = grantResults != null && grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED;
		emitSignal("permission_result", ok);
	}

	// ------------------------------------------------------------------ canais
	/** json: [{"id":..., "name":..., "desc":..., "importance": 2|3|4}] */
	@UsedByGodot
	public void createChannels(String json) {
		if (Build.VERSION.SDK_INT < 26) return;
		try {
			Context c = ctx();
			if (c == null) return;
			NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
			JSONArray arr = new JSONArray(json);
			for (int i = 0; i < arr.length(); i++) {
				JSONObject o = arr.getJSONObject(i);
				int imp = o.optInt("importance", NotificationManager.IMPORTANCE_DEFAULT);
				NotificationChannel ch = new NotificationChannel(o.getString("id"), o.optString("name", "Rumo ao Estrelato"), imp);
				ch.setDescription(o.optString("desc", ""));
				ch.enableVibration(o.optBoolean("vibrate", false));
				if (imp <= NotificationManager.IMPORTANCE_LOW) ch.setSound(null, null);
				ch.setLockscreenVisibility(o.optBoolean("private", false) ? android.app.Notification.VISIBILITY_PRIVATE : android.app.Notification.VISIBILITY_PUBLIC);
				nm.createNotificationChannel(ch);
			}
		} catch (Throwable t) {
			Log.w(TAG, "createChannels", t);
		}
	}

	// ------------------------------------------------------------------ agendamento
	/**
	 * Agenda (ou substitui) a notificação `id` para `atMs` (epoch em milissegundos).
	 * private_text: texto discreto mostrado na tela bloqueada (vazio = mostra o normal).
	 */
	@UsedByGodot
	public boolean schedule(int id, String atMs, String channel, String title, String body, String target, String privateText) {
		try {
			Context c = ctx();
			if (c == null) return false;
			long at = Long.parseLong(atMs);
			JSONObject o = new JSONObject();
			o.put("id", id);
			o.put("at", at);
			o.put("ch", channel);
			o.put("title", title);
			o.put("body", body);
			o.put("target", target);
			o.put("priv", privateText);
			NotifyStore.put(c, o);
			NotifyStore.arm(c, o);
			return true;
		} catch (Throwable t) {
			Log.w(TAG, "schedule", t);
			return false;
		}
	}

	@UsedByGodot
	public void cancel(int id) {
		try {
			Context c = ctx();
			if (c != null) NotifyStore.cancel(c, id);
		} catch (Throwable t) {
			Log.w(TAG, "cancel", t);
		}
	}

	@UsedByGodot
	public void cancelAll() {
		try {
			Context c = ctx();
			if (c != null) NotifyStore.cancelAll(c);
		} catch (Throwable t) {
			Log.w(TAG, "cancelAll", t);
		}
	}

	/** Quantos agendamentos estão guardados (diagnóstico e testes). */
	@UsedByGodot
	public int scheduledCount() {
		try {
			Context c = ctx();
			return c == null ? 0 : NotifyStore.all(c).length();
		} catch (Throwable t) {
			return 0;
		}
	}

	// ------------------------------------------------------------------ deep link
	/** Destino da notificação que abriu (ou trouxe de volta) o jogo. Lê uma vez e limpa. */
	@UsedByGodot
	public String consumeLaunchTarget() {
		readIntent();
		String t = launchTarget;
		launchTarget = "";
		return t;
	}

	private void readIntent() {
		try {
			Activity a = getActivity();
			if (a == null) return;
			Intent i = a.getIntent();
			if (i != null && i.hasExtra(NotifyReceiver.EXTRA_TARGET)) {
				String t = i.getStringExtra(NotifyReceiver.EXTRA_TARGET);
				i.removeExtra(NotifyReceiver.EXTRA_TARGET);
				if (t != null && !t.isEmpty()) launchTarget = t;
			}
		} catch (Throwable t) {
			Log.w(TAG, "readIntent", t);
		}
	}

	@Override
	public void onMainResume() {
		// o jogo já estava aberto e o jogador tocou numa notificação: avisa o GDScript
		readIntent();
		if (!launchTarget.isEmpty()) emitSignal("notification_opened", launchTarget);
	}
}
