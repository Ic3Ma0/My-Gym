package app.fortyfivelb.forty_five_lb

import android.os.Build
import android.os.Bundle

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Flutter's first frame already contains the logo and owns the fade.
            splashScreen.setOnExitAnimationListener { it.remove() }
        }
    }

    override fun onResume() {
        super.onResume()
        RestActions.render(this)
    }

    private var restChannel: MethodChannel? = null

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == RestActions.OPEN) restChannel?.invokeMethod("open", null)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        RestActions.changed = null
        restChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun configureRest(engine: FlutterEngine) {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "45lb/rest")
        restChannel = channel
        RestActions.changed = { channel.invokeMethod("changed", null) }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    RestActions.start(this, org.json.JSONObject(call.arguments as Map<*, *>))
                }
                "control" -> RestActions.control(this, org.json.JSONObject(call.arguments as Map<*, *>))
                "sync" -> RestActions.sync(this, org.json.JSONObject(call.arguments as Map<*, *>))
                "read" -> Unit
                "open" -> {
                    val state = RestActions.current(this)
                    val tapped = intent.action == RestActions.OPEN &&
                        intent.getStringExtra("revision") == state?.getString("revision")
                    if (intent.action == RestActions.OPEN) intent.action = null
                    result.success(if (tapped) state?.toString() else null)
                    return@setMethodCallHandler
                }
                else -> {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
            }
            result.success(RestActions.current(this)?.toString())
        }
    }

    private var photoResult: MethodChannel.Result? = null
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:android.content.Intent?) {
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode!=452) return
        val result=photoResult ?: return
        photoResult=null
        val uri=data?.data
        if(resultCode!=RESULT_OK || uri==null){result.success(null);return}
        Thread {
            try {
                val bounds=android.graphics.BitmapFactory.Options().apply {inJustDecodeBounds=true}
                contentResolver.openInputStream(uri)?.use{android.graphics.BitmapFactory.decodeStream(it,null,bounds)}
                var sample=1
                while(maxOf(bounds.outWidth,bounds.outHeight)/sample>1600) sample*=2
                val options=android.graphics.BitmapFactory.Options().apply{inSampleSize=sample}
                val image=contentResolver.openInputStream(uri)?.use{android.graphics.BitmapFactory.decodeStream(it,null,options)} ?: error("image")
                val out=java.io.ByteArrayOutputStream()
                image.compress(android.graphics.Bitmap.CompressFormat.JPEG,85,out);image.recycle()
                runOnUiThread{result.success(out.toByteArray())}
            } catch(e:Exception){runOnUiThread{result.error("photo",e.message,null)}}
        }.start()
    }
    private var permissionResult: MethodChannel.Result? = null
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 451) RestActions.render(this)
        if(requestCode==451) {
            if(grantResults.firstOrNull()==android.content.pm.PackageManager.PERMISSION_GRANTED) permissionResult?.success(null)
            else permissionResult?.error("permission","未允许通知",null)
            permissionResult=null
        }
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        configureRest(flutterEngine)
        AppUpdate(this, flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"45lb/workout").setMethodCallHandler { call,result ->
            when(call.method) {
                "photo" -> {
                    photoResult=result
                    startActivityForResult(android.content.Intent(android.content.Intent.ACTION_OPEN_DOCUMENT).setType("image/*").addCategory(android.content.Intent.CATEGORY_OPENABLE),452)
                }
                "share" -> try {
                    val dir=java.io.File(cacheDir,"workout-cards");dir.mkdirs()
                    val file=java.io.File(dir,"45-LB-workout.png");file.writeBytes(call.arguments as ByteArray)
                    val uri=androidx.core.content.FileProvider.getUriForFile(this,packageName+".cards",file)
                    val share=android.content.Intent(android.content.Intent.ACTION_SEND).setType("image/png").putExtra(android.content.Intent.EXTRA_STREAM,uri).addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    startActivity(android.content.Intent.createChooser(share,"分享训练卡"));result.success(null)
                }catch(e:Exception){result.error("share",e.message,null)}
                "restOffer" -> result.success(Build.VERSION.SDK_INT >= 33 &&
                    !getSharedPreferences("rest", MODE_PRIVATE).getBoolean("asked", false) &&
                    checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)
                        != android.content.pm.PackageManager.PERMISSION_GRANTED)
                "hideRestOffer" -> {
                    getSharedPreferences("rest", MODE_PRIVATE).edit().putBoolean("asked", true).apply()
                    result.success(null)
                }
                "permission" -> if(android.os.Build.VERSION.SDK_INT>=33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=android.content.pm.PackageManager.PERMISSION_GRANTED) {
                    permissionResult=result;requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),451)
                } else result.success(null)
                "reminders" -> {WorkoutActions.reminders(this,call.argument<List<Int>>("days").orEmpty().map{it.toString()}.toSet());result.success(null)}
                "lock" -> {WorkoutActions.showLock(this,org.json.JSONObject(call.arguments as Map<*,*>));result.success(null)}
                "clearLock" -> {WorkoutActions.clear(this);result.success(null)}
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "45lb/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "directory") result.success(filesDir.absolutePath)
                else result.notImplemented()
            }
    }
}
