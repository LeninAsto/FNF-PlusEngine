package org.haxe.lime;

import android.app.ActivityManager;
import android.content.Context;
import android.media.AudioAttributes;
import android.media.AudioFocusRequest;
import android.media.AudioManager;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.content.pm.PackageManager;
import android.content.res.AssetManager;
::if (ANDROID_USE_ANDROIDX)::
import androidx.activity.result.ActivityResult;
import androidx.activity.result.ActivityResultCallback;
import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.core.content.FileProvider;
import ::APP_PACKAGE::.BuildConfig;
::end::
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.os.VibratorManager;
import android.view.DisplayCutout;
import android.util.DisplayMetrics;
import android.util.Log;
import android.view.KeyCharacterMap;
import android.view.KeyEvent;
import android.view.OrientationEventListener;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.webkit.MimeTypeMap;
::if (ANDROID_TARGET_SDK_VERSION >= 33)::
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;
::end::
import android.Manifest;
import org.haxe.extension.Extension;
import org.libsdl.app.SDLActivity;
import org.haxe.lime.FileDialog;

import java.io.File;
import java.util.ArrayList;
import java.util.List;


public class GameActivity extends SDLActivity {


	private static final String FORCE_LANDSCAPE_EXTRA = "org.haxe.lime.forceLandscapeBeforeSdl";

	private static AudioManager audioManager;
	private static AudioFocusRequest audioFocusRequest;
	private static AudioManager.OnAudioFocusChangeListener afChangeListener;
	private static AssetManager assetManager;
	private static List<Extension> extensions;
	// TODO: Handle the rest of the callbacks for filedialogs?
	private static List<FileDialog> filedialogs;
	private static DisplayMetrics metrics;
	private static DisplayCutout displayCutout;
	private static Vibrator vibrator;
	private static OrientationEventListener orientationListener;
	private static HaxeObject deviceOrientationListener;
	private static int deviceOrientation = SDL_ORIENTATION_UNKNOWN;
	private ActivityResultLauncher<Intent> openDocumentLauncher;
	private ActivityResultLauncher<Intent> saveDocumentLauncher;
	private ActivityResultLauncher<Intent> documentTreeLauncher;
	private FileDialog pendingOpenDialog;
	private FileDialog pendingSaveDialog;
	private FileDialog pendingDocumentTreeDialog;
	::if (ANDROID_TARGET_SDK_VERSION >= 33)::
	private OnBackInvokedCallback systemBackCallback;
	::end::

	public Handler handler;

	public static void setDeviceOrientationListener (HaxeObject object) {

		deviceOrientationListener = object;
		if (deviceOrientationListener != null)
		{
			deviceOrientationListener.call1("onOrientationChanged", deviceOrientation);
		}

	}

	public static double getDisplayXDPI () {

		if (metrics == null) {

			metrics = Extension.mainContext.getResources ().getDisplayMetrics ();

		}

		return metrics.xdpi;

	}

	public static int[] getDisplaySafeAreaInsets () {

		if (displayCutout == null) {

			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {

				WindowInsets windowInsets = ((GameActivity)Extension.mainContext).getWindow().getDecorView().getRootWindowInsets();

				if (windowInsets != null) {

					displayCutout = windowInsets.getDisplayCutout();

				}
			}
		}

		int[] result = {0, 0, 0, 0};

		if (displayCutout != null) {

			result[0] = displayCutout.getSafeInsetLeft();
			result[1] = displayCutout.getSafeInsetTop();
			result[2] = displayCutout.getSafeInsetRight();
			result[3] = displayCutout.getSafeInsetBottom();

		}

		return result;

	}


	protected String[] getLibraries () {

		return new String[] {
			::foreach ndlls::"::name::",
			::end::"ApplicationMain"
		};

	}


	@Override protected String getMainSharedObject () {

		return "libApplicationMain.so";

	}


	@Override protected String getMainFunction () {

		return "hxcpp_main";

	}


	@SuppressWarnings("deprecation")
	@Override protected void onActivityResult (int requestCode, int resultCode, Intent data) {

		for (Extension extension : extensions) {

			if (!extension.onActivityResult (requestCode, resultCode, data)) {

				return;

			}

		}

		if (filedialogs != null) {
			for (FileDialog fileDialog : filedialogs) {
				fileDialog.onActivityResult (requestCode, resultCode, data);
			}
		}

		super.onActivityResult (requestCode, resultCode, data);

	}


	@SuppressWarnings("deprecation")
	@Override public void onBackPressed () {

		dispatchSystemBackButton ();

	}


	private boolean extensionsHandleSystemBack () {

		if (extensions == null) {

			return true;

		}

		for (Extension extension : extensions) {

			if (!extension.onBackPressed ()) {

				return false;

			}

		}

		return true;

	}


	private void dispatchSystemBackButton () {

		if (!extensionsHandleSystemBack ()) {

			return;

		}

		SDLActivity.onNativeKeyDown (KeyEvent.KEYCODE_BACK);
		SDLActivity.onNativeKeyUp (KeyEvent.KEYCODE_BACK);

	}

	public static FileDialog creatFileDialog(final HaxeObject haxeObject)
	{
		FileDialog fileDialog = new FileDialog(haxeObject);
		if (filedialogs == null)
		{
			filedialogs = new ArrayList<FileDialog> ();
		}
		filedialogs.add(fileDialog);
		return fileDialog;
	}

	public void launchFileDialog (final FileDialog fileDialog, final Intent intent, final int requestCode) {

		switch (requestCode) {

			case FileDialog.OPEN_REQUEST_CODE:
				pendingOpenDialog = fileDialog;
				openDocumentLauncher.launch (intent);
				break;

			case FileDialog.SAVE_REQUEST_CODE:
				pendingSaveDialog = fileDialog;
				saveDocumentLauncher.launch (intent);
				break;

			case FileDialog.DOCUMENT_TREE_REQUEST_CODE:
				pendingDocumentTreeDialog = fileDialog;
				documentTreeLauncher.launch (intent);
				break;

			default:
				Log.e ("GameActivity", "Unknown file dialog request code: " + requestCode);
				fileDialog.onActivityResult (requestCode, RESULT_CANCELED, null);
				break;

		}

	}

	private void registerFileDialogLaunchers () {

		openDocumentLauncher = registerForActivityResult (
			new ActivityResultContracts.StartActivityForResult (),
			new ActivityResultCallback<ActivityResult> () {

				@Override public void onActivityResult (ActivityResult result) {

					dispatchFileDialogResult (pendingOpenDialog, FileDialog.OPEN_REQUEST_CODE, result);
					pendingOpenDialog = null;

				}

			}
		);

		saveDocumentLauncher = registerForActivityResult (
			new ActivityResultContracts.StartActivityForResult (),
			new ActivityResultCallback<ActivityResult> () {

				@Override public void onActivityResult (ActivityResult result) {

					dispatchFileDialogResult (pendingSaveDialog, FileDialog.SAVE_REQUEST_CODE, result);
					pendingSaveDialog = null;

				}

			}
		);

		documentTreeLauncher = registerForActivityResult (
			new ActivityResultContracts.StartActivityForResult (),
			new ActivityResultCallback<ActivityResult> () {

				@Override public void onActivityResult (ActivityResult result) {

					dispatchFileDialogResult (pendingDocumentTreeDialog, FileDialog.DOCUMENT_TREE_REQUEST_CODE, result);
					pendingDocumentTreeDialog = null;

				}

			}
		);

	}

	private void dispatchFileDialogResult (FileDialog fileDialog, int requestCode, ActivityResult result) {

		if (fileDialog != null) {

			fileDialog.onActivityResult (requestCode, result.getResultCode (), result.getData ());

		}

	}

	@SuppressWarnings("deprecation")
	protected void onCreate (Bundle state) {

		LimeCrashHandler.install (this);

		if (getIntent ().getBooleanExtra (FORCE_LANDSCAPE_EXTRA, false)) {

			setRequestedOrientation (ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE);

		}

		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && Build.VERSION.SDK_INT < 35) {

			getWindow ().addFlags (WindowManager.LayoutParams.FLAG_TRANSLUCENT_STATUS);

		}

		super.onCreate (state);
		registerFileDialogLaunchers ();

		orientationListener = new OrientationEventListener(this) {

			public void onOrientationChanged(int degrees) {

				int orientation = SDL_ORIENTATION_UNKNOWN;
				if (degrees >= 315 || (degrees >= 0 && degrees < 45))
				{
					orientation = SDL_ORIENTATION_PORTRAIT;
				}
				else if	(degrees >= 45 && degrees < 135)
				{
					orientation = SDL_ORIENTATION_LANDSCAPE_FLIPPED;
				}
				else if	(degrees >= 135 && degrees < 225)
				{
					orientation = SDL_ORIENTATION_PORTRAIT_FLIPPED;
				}
				else if	(degrees >= 225 && degrees < 315)
				{
					orientation = SDL_ORIENTATION_LANDSCAPE;
				}

				if (deviceOrientation != orientation) {
					deviceOrientation = orientation;
					if (deviceOrientationListener != null)
					{
						deviceOrientationListener.call1("onOrientationChanged", deviceOrientation);
					}
				}

			}

		};

		audioManager = (AudioManager) getSystemService(Context.AUDIO_SERVICE);

		afChangeListener = new AudioManager.OnAudioFocusChangeListener() {
			@Override
			public void onAudioFocusChange(int focusChange) {
				switch (focusChange) {
					case AudioManager.AUDIOFOCUS_GAIN:
						break;
					case AudioManager.AUDIOFOCUS_LOSS:
						break;
					case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT:
						break;
					case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK:
						break;
				}
			}
		};

		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			AudioAttributes audioAttributes = new AudioAttributes.Builder()
					.setUsage(AudioAttributes.USAGE_GAME)
					.setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
					.build();

			audioFocusRequest = new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
					.setAudioAttributes(audioAttributes)
					.setOnAudioFocusChangeListener(afChangeListener)
					.setAcceptsDelayedFocusGain(true)
					.build();
		}

		assetManager = getAssets ();

		if (checkSelfPermission(Manifest.permission.VIBRATE) == PackageManager.PERMISSION_GRANTED) {

			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
				VibratorManager manager = (VibratorManager)getSystemService (Context.VIBRATOR_MANAGER_SERVICE);
				vibrator = manager != null ? manager.getDefaultVibrator () : null;
			} else {
				vibrator = (Vibrator)getSystemService (Context.VIBRATOR_SERVICE);
			}

		}

		handler = new Handler (Looper.getMainLooper ());

		Extension.assetManager = assetManager;
		Extension.callbackHandler = handler;
		Extension.mainActivity = this;
		Extension.mainContext = this;
		Extension.mainView = mLayout;
		Extension.packageName = getApplicationContext ().getPackageName ();

		::if (ANDROID_TARGET_SDK_VERSION >= 33)::
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {

			systemBackCallback = new OnBackInvokedCallback () {

				@Override public void onBackInvoked () {

					dispatchSystemBackButton ();

				}

			};

			getOnBackInvokedDispatcher ().registerOnBackInvokedCallback (
				OnBackInvokedDispatcher.PRIORITY_DEFAULT,
				systemBackCallback
			);

		}
		::end::

		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {

			switch ("::ANDROID_DISPLAY_CUTOUT::") {

				case "always":
					getWindow().getAttributes().layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS;
					break;

				case "never":
					getWindow().getAttributes().layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_NEVER;
					break;

				case "shortEdges":
					getWindow().getAttributes().layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
					break;

				case "default":
					getWindow().getAttributes().layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT;
					break;

				default:
					getWindow().getAttributes().layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT;
					break;

			}

		}

		if (extensions == null) {

			extensions = new ArrayList<Extension> ();
			::if (ANDROID_EXTENSIONS != null)::::foreach ANDROID_EXTENSIONS::
			extensions.add (new ::__current__:: ());::end::::end::

		}

		for (Extension extension : extensions) {

			extension.onCreate (state);

		}

		if (filedialogs != null) {
			for (FileDialog fileDialog : filedialogs) {
				fileDialog.onCreate (state);
			}
		}
	}


	@Override protected void onDestroy () {

		::if (ANDROID_TARGET_SDK_VERSION >= 33)::
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && systemBackCallback != null) {

			getOnBackInvokedDispatcher ().unregisterOnBackInvokedCallback (systemBackCallback);
			systemBackCallback = null;

		}
		::end::

		for (Extension extension : extensions) {

			extension.onDestroy ();

		}

		super.onDestroy ();

	}


	@Override public void onLowMemory () {

		super.onLowMemory ();

		for (Extension extension : extensions) {

			extension.onLowMemory ();

		}

	}


	@Override protected void onNewIntent (final Intent intent) {

		for (Extension extension : extensions) {

			extension.onNewIntent (intent);

		}

		super.onNewIntent (intent);

	}


	@Override protected void onPause () {

		if (vibrator != null) {

			vibrator.cancel ();

		}

		orientationListener.disable();

		super.onPause ();

		for (Extension extension : extensions) {

			extension.onPause ();

		}

	}


	::if (ANDROID_TARGET_SDK_VERSION >= 23)::
	@Override public void onRequestPermissionsResult (int requestCode, String permissions[], int[] grantResults) {

		for (Extension extension : extensions) {

			if (!extension.onRequestPermissionsResult (requestCode, permissions, grantResults)) {

				return;

			}

		}

		super.onRequestPermissionsResult (requestCode, permissions, grantResults);

	}
	::end::


	@Override protected void onRestart () {

		super.onRestart ();

		for (Extension extension : extensions) {

			extension.onRestart ();

		}

	}


	@SuppressWarnings("deprecation")
	@Override protected void onResume () {

		super.onResume ();

		orientationListener.enable();

		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

			audioManager.requestAudioFocus(audioFocusRequest);

		} else {

			audioManager.requestAudioFocus(
				afChangeListener,
				AudioManager.STREAM_MUSIC,
				AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
			);

		}

		for (Extension extension : extensions) {

			extension.onResume ();

		}

	}


	@Override protected void onRestoreInstanceState (Bundle savedState) {

		super.onRestoreInstanceState (savedState);

		for (Extension extension : extensions) {

			extension.onRestoreInstanceState (savedState);

		}

	}


	@Override protected void onSaveInstanceState (Bundle outState) {

		super.onSaveInstanceState (outState);

		for (Extension extension : extensions) {

			extension.onSaveInstanceState (outState);

		}

	}


	@Override protected void onStart () {

		super.onStart ();

		for (Extension extension : extensions) {

			extension.onStart ();

		}

	}


	@SuppressWarnings("deprecation")
	@Override protected void onStop () {

		super.onStop ();

		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

			audioManager.abandonAudioFocusRequest(audioFocusRequest);

		} else {

			audioManager.abandonAudioFocus(afChangeListener);

		}

		for (Extension extension : extensions) {

			extension.onStop ();

		}

	}


	::if (ANDROID_TARGET_SDK_VERSION >= 14)::
	@Override public void onTrimMemory (int level) {

		if (Build.VERSION.SDK_INT >= 14) {

			super.onTrimMemory (level);

			for (Extension extension : extensions) {

				extension.onTrimMemory (level);

			}

		}

	}
	::end::


	public static void openFile(String path) {
    	try {
        	String extension = path;
        	int index = path.lastIndexOf('.');

        	if (index > 0) {
         	   extension = path.substring(index + 1);
        	}

        	String mimeType = MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension);
        	File file = new File(path);

			Uri uri;
			::if (ANDROID_USE_ANDROIDX)::
			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) { // Android 7.0+
    			uri = FileProvider.getUriForFile(Extension.mainActivity, BuildConfig.APPLICATION_ID + ".fileprovider", file);
			} else { // Android 5.0 - 6.0
    			uri = Uri.fromFile(file);
			}
			::else::
			uri = Uri.fromFile(file);
			::end::

        	Intent intent = new Intent();
        	intent.setAction(Intent.ACTION_VIEW);
        	intent.setDataAndType(uri, mimeType);
			intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        	//intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);

        	Extension.mainActivity.startActivity(intent);

    	} catch (Exception e) {
			Log.e("GameActivity", e.toString());
    	}
	}


	public static void openURL (String url, String target) {

		Intent browserIntent = new Intent (Intent.ACTION_VIEW).setData (Uri.parse (url));

		try {

			Extension.mainActivity.startActivity (browserIntent);

		} catch (Exception e) {

			Log.e ("GameActivity", e.toString ());
			return;

		}

	}


	public static void postUICallback (final long handle) {

		Extension.callbackHandler.post (new Runnable () {

			@Override public void run () {

				Lime.onCallback (handle);

			}

		});

	}


	@SuppressWarnings("deprecation")
	public static void vibrate (int period, int duration) {

		if (vibrator == null || !vibrator.hasVibrator () || period < 0 || duration <= 0) {

			return;

		}

		if (period == 0) {

			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

				vibrator.vibrate (VibrationEffect.createOneShot (duration, VibrationEffect.DEFAULT_AMPLITUDE));

			} else {

				vibrator.vibrate (duration);

			}

		} else {

			// each period has two halves (vibrator off/vibrator on), and each half requires a separate entry in the array
			int periodMS = (int)Math.ceil (period / 2.0);
			int count = (int)Math.ceil (duration / (double) periodMS);
			long[] pattern = new long[count];

			// the first entry is the delay before vibration starts, so leave it as 0
			for (int i = 1; i < count; i++) {

				pattern[i] = periodMS;

			}

			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

				vibrator.vibrate (VibrationEffect.createWaveform (pattern, -1));

			} else {

				vibrator.vibrate (pattern, -1);

			}

		}

	}


	public static long getTotalMemory () {

		android.app.ActivityManager activityManager = (android.app.ActivityManager) Extension.mainContext.getSystemService(Context.ACTIVITY_SERVICE);
		android.app.ActivityManager.MemoryInfo memoryInfo = new android.app.ActivityManager.MemoryInfo();
		activityManager.getMemoryInfo(memoryInfo);
		
		return memoryInfo.totalMem;

	}


	public static long getAvailableMemory () {

		android.app.ActivityManager activityManager = (android.app.ActivityManager) Extension.mainContext.getSystemService(Context.ACTIVITY_SERVICE);
		android.app.ActivityManager.MemoryInfo memoryInfo = new android.app.ActivityManager.MemoryInfo();
		activityManager.getMemoryInfo(memoryInfo);
		
		return memoryInfo.availMem;

	}


}
