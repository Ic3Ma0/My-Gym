package app.fortyfivelb.forty_five_lb

import android.app.*
import android.content.*
import android.os.Build
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.UUID
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

class WorkoutActions : BroadcastReceiver() {
    companion object {
        private const val channel = "training"
        private const val lockId = 451
        private const val reminderId = 452
        private fun prefs(c: Context) = c.getSharedPreferences("workout", Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(NotificationManager::class.java)
        private fun builder(c: Context): Notification.Builder {
            val b = if (Build.VERSION.SDK_INT >= 26) {
                manager(c).createNotificationChannel(NotificationChannel(channel,"训练", NotificationManager.IMPORTANCE_DEFAULT))
                Notification.Builder(c, channel)
            } else Notification.Builder(c)
            return b.setSmallIcon(android.R.drawable.ic_menu_agenda).setVisibility(Notification.VISIBILITY_PUBLIC)
                .setContentIntent(PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
        }
        fun clear(c: Context) {
            prefs(c).edit().remove("lock").commit()
            manager(c).cancel(lockId)
        }
        // Runs on the main thread, serialized with onReceive and showLock.
        fun retireRecordedLock(c: Context, ids: List<String>): Boolean {
            val state = prefs(c)
            val payload = state.getString("lock", null) ?: return true
            if (JSONObject(payload).optString("token") !in ids) return true
            if (!state.edit().remove("lock").commit()) return false
            manager(c).cancel(lockId)
            return true
        }
        fun showLock(c: Context, row: JSONObject) {
            val token = UUID.randomUUID().toString()
            row.put("token", token)
            row.put("expires", System.currentTimeMillis() + 12*3600*1000L)
            prefs(c).edit().putString("lock",row.toString()).commit()
            val intent = Intent(c,WorkoutActions::class.java).setAction("log").setData(android.net.Uri.parse("fit45://set/"+token))
            val action = PendingIntent.getBroadcast(c,lockId,intent,PendingIntent.FLAG_IMMUTABLE)
            val note = builder(c).setContentTitle(row.getString("exercise")).setContentText(row.getString("label"))
                .addAction(android.R.drawable.ic_input_add,"记下一组",action).setOnlyAlertOnce(true).setOngoing(true)
            manager(c).notify(lockId,note.build())
        }
        fun reminders(c: Context, days: Set<String>) {
            prefs(c).edit().putStringSet("days",days).commit()
            val alarm = c.getSystemService(AlarmManager::class.java)
            for (day in 1..7) {
                val intent = Intent(c,WorkoutActions::class.java).setAction("day").putExtra("day",day)
                val pending = PendingIntent.getBroadcast(c,500+day,intent,PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
                alarm.cancel(pending)
                if (!days.contains(day.toString())) continue
                val time = Calendar.getInstance()
                time.set(Calendar.HOUR_OF_DAY,8); time.set(Calendar.MINUTE,0); time.set(Calendar.SECOND,0); time.set(Calendar.MILLISECOND,0)
                while(time.get(Calendar.DAY_OF_WEEK)!=day%7+1 || time.timeInMillis<=System.currentTimeMillis()) time.add(Calendar.DATE,1)
                alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time.timeInMillis,pending)
            }
        }
    }
    override fun onReceive(c: Context, intent: Intent) {
        when(intent.action) {
            "log" -> {
                val payload = prefs(c).getString("lock",null) ?: return
                val row=JSONObject(payload)
                val id=row.getString("token")
                if(id!=intent.data?.lastPathSegment) return
                if(row.optLong("expires")<System.currentTimeMillis()){clear(c);return}
                try {
                    val folder=File(c.filesDir,"lock-sets");folder.mkdirs()
                    val output=File(folder,"$id.json")
                    val clock=SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'",Locale.US).apply{timeZone=TimeZone.getTimeZone("UTC")}
                    row.put("eventId",id).put("time",clock.format(java.util.Date()))
                    if(!output.exists()) {
                        val temp=File(folder,"$id.tmp");temp.writeText(row.toString()); android.system.Os.rename(temp.path,output.path)
                    }
                    if (row.has("restSeconds")) {
                        val done = row.optInt("completed") + 1
                        row.put("completed", done)
                        val name = row.getString("exercise")
                        val next = if (done < row.getInt("targetSets")) {
                            "接下来 · $name · 第${done + 1}组"
                        } else row.optString("afterGoal", "$name · 已达目标")
                        RestActions.start(c, JSONObject().put("seconds", row.getInt("restSeconds"))
                            .put("source", id).put("start", System.currentTimeMillis())
                            .put("workout", row.getString("workout")).put("exercise", name)
                            .put("next", next))
                        RestActions.changed?.invoke()
                    }
                    showLock(c,row)
                } catch(e:Exception){manager(c).notify(453,builder(c).setContentTitle("这组未能保存，请打开 My Gym 重试").build())}
            }
            "day" -> {
                manager(c).notify(reminderId,builder(c).setAutoCancel(true).setContentTitle("My Gym · 今天是训练日").setContentText("打开今日训练，看看今天可练的动作。").build())
                reminders(c,prefs(c).getStringSet("days",emptySet())!!.toSet())
            }
            Intent.ACTION_BOOT_COMPLETED,Intent.ACTION_TIMEZONE_CHANGED,Intent.ACTION_TIME_CHANGED -> {
                reminders(c,prefs(c).getStringSet("days",emptySet())!!.toSet())
                RestActions.render(c)
            }
        }
    }
}
