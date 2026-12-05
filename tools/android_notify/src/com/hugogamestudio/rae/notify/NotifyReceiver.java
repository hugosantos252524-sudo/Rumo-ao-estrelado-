package com.hugogamestudio.rae.notify;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.util.Log;

import org.json.JSONObject;

/**
 * Recebe o alarme e mostra a notificação (funciona com o jogo fechado). Também rearma os
 * agendamentos depois de reiniciar o aparelho ou atualizar o app.
 * Tocar na notificação abre o jogo com o destino (deep link) no extra "rae_target".
 */
public class NotifyReceiver extends BroadcastReceiver {
	static final String ACTION_FIRE = "com.hugogamestudio.rae.notify.FIRE";
	static final String EXTRA_ID = "rae_id";
	static final String EXTRA_TARGET = "rae_target";

	@Override
	public void onReceive(Context c, Intent intent) {
		try {
			String action = intent.getAction();
			if (Intent.ACTION_BOOT_COMPLETED.equals(action) || Intent.ACTION_MY_PACKAGE_REPLACED.equals(action)) {
				NotifyStore.rearmAll(c);
				return;
			}
			if (!ACTION_FIRE.equals(action)) return;
			int id = intent.getIntExtra(EXTRA_ID, -1);
			JSONObject o = NotifyStore.get(c, id);
			NotifyStore.remove(c, id);
			if (o == null) return;   // cancelado depois de agendado
			show(c, o);
		} catch (Throwable t) {
			Log.w(RAENotifyPlugin.TAG, "onReceive", t);
		}
	}

	static int smallIcon(Context c) {
		int r = c.getResources().getIdentifier("rae_notify", "drawable", c.getPackageName());
		if (r == 0) r = c.getResources().getIdentifier("icon", "mipmap", c.getPackageName());
		return r != 0 ? r : android.R.drawable.ic_dialog_info;
	}

	static void show(Context c, JSONObject o) throws Exception {
		NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
		if (Build.VERSION.SDK_INT >= 24 && !nm.areNotificationsEnabled()) return;
		int id = o.getInt("id");
		Intent launch = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
		if (launch == null) return;
		launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
		launch.putExtra(EXTRA_TARGET, o.optString("target", ""));
		launch.setData(Uri.parse("rae://notify/" + id));   // intents distintos por notificação
		int flags = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0);
		PendingIntent content = PendingIntent.getActivity(c, id, launch, flags);
		Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(c, o.optString("ch", "carreira")) : new Notification.Builder(c);
		b.setSmallIcon(smallIcon(c))
				.setContentTitle(o.optString("title", "Rumo ao Estrelato"))
				.setContentText(o.optString("body", ""))
				.setStyle(new Notification.BigTextStyle().bigText(o.optString("body", "")))
				.setContentIntent(content)
				.setAutoCancel(true)
				.setColor(0xFFE0283C)
				.setShowWhen(true);
		String priv = o.optString("priv", "");
		if (!priv.isEmpty()) {
			// tela bloqueada: só o texto discreto (sem detalhes pessoais)
			b.setVisibility(Notification.VISIBILITY_PRIVATE);
			Notification.Builder pub = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(c, o.optString("ch", "carreira")) : new Notification.Builder(c);
			pub.setSmallIcon(smallIcon(c)).setContentTitle("Rumo ao Estrelato").setContentText(priv).setColor(0xFFE0283C);
			b.setPublicVersion(pub.build());
		}
		if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_DEFAULT);
		nm.notify(id, b.build());
	}
}
