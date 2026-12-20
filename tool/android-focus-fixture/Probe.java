package org.ocfproject.test.focus;
import android.app.*;
import android.content.Intent;
import android.media.*;
import android.os.*;
import android.util.Log;

public class Probe extends Activity {
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        Intent i = new Intent(this, Lease.class);
        i.putExtra("gain", getIntent().getIntExtra("gain", AudioManager.AUDIOFOCUS_GAIN_TRANSIENT));
        i.putExtra("delay", getIntent().getIntExtra("delay", 6000));
        i.putExtra("hold", getIntent().getIntExtra("hold", 10000));
        startForegroundService(i);
        finish();
    }
    public static class Lease extends Service {
        final Handler h = new Handler(Looper.getMainLooper());
        AudioManager a;
        AudioFocusRequest request;
        @Override public IBinder onBind(Intent i) { return null; }
        @Override public int onStartCommand(Intent i, int flags, int id) {
            NotificationManager n = getSystemService(NotificationManager.class);
            n.createNotificationChannel(new NotificationChannel("probe","Synthetic Focus Probe",NotificationManager.IMPORTANCE_LOW));
            startForeground(17, new Notification.Builder(this,"probe").setSmallIcon(android.R.drawable.ic_media_pause).setContentTitle("Synthetic Focus Probe").build());
            a = getSystemService(AudioManager.class);
            int gain = i.getIntExtra("gain", AudioManager.AUDIOFOCUS_GAIN_TRANSIENT);
            int hold = i.getIntExtra("hold", 10000);
            h.postDelayed(() -> {
                request = new AudioFocusRequest.Builder(gain)
                    .setAudioAttributes(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
                    .setOnAudioFocusChangeListener(x -> {},h).build();
                Log.i("OCF_TEST_FOCUS", "requested="+gain+" granted="+a.requestAudioFocus(request));
                h.postDelayed(() -> { a.abandonAudioFocusRequest(request); request=null; Log.i("OCF_TEST_FOCUS","released"); stopSelf(); }, hold);
            }, i.getIntExtra("delay", 6000));
            return START_NOT_STICKY;
        }
        @Override public void onDestroy() {
            h.removeCallbacksAndMessages(null);
            if (request != null) a.abandonAudioFocusRequest(request);
            super.onDestroy();
        }
    }
}
