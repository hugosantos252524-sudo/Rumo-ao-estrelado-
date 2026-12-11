package com.hugogamestudio.rae.notify;

import android.app.Activity;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * v21.8: ponte das notificações do sistema sem o build Gradle.
 *
 * O GDScript chama estes métodos estáticos com o JavaClassWrapper do Godot, passando a Activity
 * (AndroidRuntime.getActivity()). A classe vai num classes2.dex injetado no APK exportado
 * (tools/android_notify/inject.py), junto do NotifyReceiver declarado no manifesto.
 * Não depende de nenhuma classe do Godot. Todos os métodos engolem erros: no pior caso o jogo
 * segue só com a Central de notificações dentro do jogo.
 */
public final class RAENotifyBridge {
	private RAENotifyBridge() {}

	/** Versão da ponte (o GDScript confere se a classe está no APK). */
	public static int version() {
		return 1;
	}

	public static int sdkInt() {
		return Build.VERSION.SDK_INT;
	}

	private static Context app(Activity a) {
		if (a == null) return null;
		Context c = a.getApplicationContext();
		return c != null ? c : a;
	}

	/** O app pode mostrar notificações (permissão do Android 13+ e chave do sistema ligada). */
	public static boolean areEnabled(Activity a) {
		try {
			Context c = app(a);
			if (c == null) return false;
			NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
			if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission("android.permission.POST_NOTIFICATIONS") != android.content.pm.PackageManager.PERMISSION_GRANTED) return false;
			return Build.VERSION.SDK_INT < 24 || nm.areNotificationsEnabled();
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "areEnabled", t);
			return false;
		}
	}

	/** json: [{"id":..., "name":..., "desc":..., "importance": 2|3|4, "private": bool}] */
	public static boolean createChannels(Activity a, String json) {
		if (Build.VERSION.SDK_INT < 26) return true;
		try {
			Context c = app(a);
			if (c == null) return false;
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
			return true;
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "createChannels", t);
			return false;
		}
	}

	/**
	 * Agenda (ou substitui) a notificação id para atMs (epoch em ms, em texto para não perder
	 * precisão na ponte). privateText: texto discreto na tela bloqueada (vazio = o normal).
	 */
	public static boolean schedule(Activity a, int id, String atMs, String channel, String title, String body, String target, String privateText) {
		try {
			Context c = app(a);
			if (c == null) return false;
			JSONObject o = new JSONObject();
			o.put("id", id);
			o.put("at", Long.parseLong(atMs));
			o.put("ch", channel);
			o.put("title", title);
			o.put("body", body);
			o.put("target", target);
			o.put("priv", privateText);
			NotifyStore.put(c, o);
			NotifyStore.arm(c, o);
			return true;
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "schedule", t);
			return false;
		}
	}

	/** Mostra agora (teste do botão "Enviar notificação de teste" nas configurações). */
	public static boolean showNow(Activity a, int id, String channel, String title, String body, String target) {
		try {
			Context c = app(a);
			if (c == null) return false;
			JSONObject o = new JSONObject();
			o.put("id", id);
			o.put("at", System.currentTimeMillis());
			o.put("ch", channel);
			o.put("title", title);
			o.put("body", body);
			o.put("target", target);
			o.put("priv", "");
			NotifyReceiver.show(c, o);
			return true;
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "showNow", t);
			return false;
		}
	}

	public static void cancel(Activity a, int id) {
		try {
			Context c = app(a);
			if (c != null) NotifyStore.cancel(c, id);
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "cancel", t);
		}
	}

	public static void cancelAll(Activity a) {
		try {
			Context c = app(a);
			if (c != null) NotifyStore.cancelAll(c);
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "cancelAll", t);
		}
	}

	/** Quantos agendamentos estão guardados (diagnóstico). */
	public static int scheduledCount(Activity a) {
		try {
			Context c = app(a);
			return c == null ? 0 : NotifyStore.all(c).length();
		} catch (Throwable t) {
			return 0;
		}
	}

	/** Rearma os alarmes guardados (o aparelho reiniciou com o jogo fechado: o jogo chama ao abrir). */
	public static void rearm(Activity a) {
		try {
			Context c = app(a);
			if (c != null) NotifyStore.rearmAll(c);
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "rearm", t);
		}
	}

	/** Destino da notificação que abriu (ou trouxe de volta) o jogo. Lê uma vez e limpa. */
	public static String consumeLaunchTarget(Activity a) {
		try {
			if (a == null) return "";
			Intent i = a.getIntent();
			if (i != null && i.hasExtra(NotifyReceiver.EXTRA_TARGET)) {
				String t = i.getStringExtra(NotifyReceiver.EXTRA_TARGET);
				i.removeExtra(NotifyReceiver.EXTRA_TARGET);
				return t == null ? "" : t;
			}
		} catch (Throwable t) {
			Log.w(NotifyStore.TAG, "consumeLaunchTarget", t);
		}
		return "";
	}
}
