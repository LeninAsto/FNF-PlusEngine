package ::APP_PACKAGE::

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import org.haxe.extension.Extension

class ChartSaveActivity : ComponentActivity() {
	companion object {
		@Volatile private var pendingData: String? = null
		@Volatile private var result: String? = null
		@Volatile private var pendingOpen = false

		@JvmStatic @Synchronized fun begin(name: String, data: String): Boolean {
			if (pendingData != null || pendingOpen) return false
			val activity = Extension.mainActivity ?: return false
			pendingData = data
			result = null
			return try {
				activity.startActivity(Intent(activity, ChartSaveActivity::class.java).putExtra("name", name))
				true
			} catch (e: Exception) {
				pendingData = null
				false
			}
		}

		@JvmStatic @Synchronized fun beginOpen(): Boolean {
			if (pendingData != null || pendingOpen) return false
			val activity = Extension.mainActivity ?: return false
			pendingOpen = true
			result = null
			return try {
				activity.startActivity(Intent(activity, ChartSaveActivity::class.java).putExtra("open", true))
				true
			} catch (e: Exception) {
				pendingOpen = false
				false
			}
		}

		@JvmStatic fun read(uri: String): String? = try {
			val context = Extension.mainContext ?: throw IllegalStateException("Context unavailable")
			context.contentResolver.openInputStream(Uri.parse(uri))?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }
		} catch (e: Exception) {
			android.util.Log.e("ChartDocuments", "Unable to read document", e)
			null
		}

		@JvmStatic @Synchronized fun takeResult(): String? {
			val value = result
			result = null
			return value
		}

		@JvmStatic fun write(uri: String, data: String): String? = try {
			val context = Extension.mainContext ?: throw IllegalStateException("Context unavailable")
			val stream = context.contentResolver.openOutputStream(Uri.parse(uri), "wt")
				?: throw IllegalStateException("Unable to open the selected file")
			stream.use { it.write(data.toByteArray(Charsets.UTF_8)) }
			null
		} catch (e: Exception) { e.message ?: e.toString() }
	}
	private val openPicker = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { activityResult ->
		val data = activityResult.data
		val uri = data?.data
		result = if (activityResult.resultCode != RESULT_OK || uri == null) "cancel" else {
			try {
				val flags = (data?.flags ?: 0) and (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
				contentResolver.takePersistableUriPermission(uri, flags)
			} catch (_: SecurityException) {}
			"opened:" + uri.toString()
		}
		pendingOpen = false
		finish()
	}

	private val savePicker = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { activityResult ->
		val data = activityResult.data
		val uri = data?.data
		val contents = pendingData
		result = if (activityResult.resultCode != RESULT_OK || uri == null) "cancel"
		else if (contents == null) "error:Chart data is unavailable"
		else {
			try {
				val flags = (data?.flags ?: 0) and (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
				contentResolver.takePersistableUriPermission(uri, flags)
			} catch (_: SecurityException) {}
			val error = write(uri.toString(), contents)
			if (error == null) "saved:" + uri.toString() else "error:" + error
		}
		pendingData = null
		finish()
	}

	override fun onCreate(savedInstanceState: Bundle?) {
		super.onCreate(savedInstanceState)
		if (savedInstanceState != null) return
		try {
			if (intent.getBooleanExtra("open", false)) {
				val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
					addCategory(Intent.CATEGORY_OPENABLE)
					type = "application/json"
					addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
				}
				openPicker.launch(picker)
				return
			}
			val picker = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
				addCategory(Intent.CATEGORY_OPENABLE)
				type = "application/json"
				putExtra(Intent.EXTRA_TITLE, intent.getStringExtra("name"))
				addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
			}
			savePicker.launch(picker)
		} catch (e: Exception) {
			result = "error:" + (e.message ?: e.toString())
			pendingData = null
			pendingOpen = false
			finish()
		}
	}
}
