package com.zikray.device;

import android.content.Context;
import android.hardware.GeomagneticField;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import android.hardware.display.DisplayManager;
import android.view.Display;
import android.view.Surface;
import io.flutter.plugin.common.EventChannel;
import java.util.Map;

/** Where the top of the screen points, in degrees clockwise from true north. */
class Compass implements EventChannel.StreamHandler, SensorEventListener {
    private final SensorManager sensors;
    private final Display display;
    private final float[] rotation = new float[9];
    private final float[] upright = new float[9];
    private final float[] angles = new float[3];
    private EventChannel.EventSink sink;
    private float declination;

    Compass(Context context) {
        sensors = context.getSystemService(SensorManager.class);
        display = context.getSystemService(DisplayManager.class).getDisplay(Display.DEFAULT_DISPLAY);
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink events) {
        Sensor sensor = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR);
        if (sensor == null) {
            events.endOfStream();
            return;
        }
        Map<?, ?> place = (Map<?, ?>) arguments;
        // The sensor knows magnetic north only, the qibla is measured from true north.
        declination = new GeomagneticField(
                ((Double) place.get("latitude")).floatValue(),
                ((Double) place.get("longitude")).floatValue(),
                0,
                System.currentTimeMillis()).getDeclination();
        sink = events;
        sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI);
    }

    @Override
    public void onCancel(Object arguments) {
        sensors.unregisterListener(this);
        sink = null;
    }

    @Override
    public void onSensorChanged(SensorEvent event) {
        if (sink == null) return;
        SensorManager.getRotationMatrixFromVector(rotation, event.values);
        int x = SensorManager.AXIS_X;
        int y = SensorManager.AXIS_Y;
        switch (display.getRotation()) {
            case Surface.ROTATION_90:
                x = SensorManager.AXIS_Y;
                y = SensorManager.AXIS_MINUS_X;
                break;
            case Surface.ROTATION_180:
                x = SensorManager.AXIS_MINUS_X;
                y = SensorManager.AXIS_MINUS_Y;
                break;
            case Surface.ROTATION_270:
                x = SensorManager.AXIS_MINUS_Y;
                y = SensorManager.AXIS_X;
                break;
            default:
        }
        SensorManager.remapCoordinateSystem(rotation, x, y, upright);
        SensorManager.getOrientation(upright, angles);
        sink.success((Math.toDegrees(angles[0]) + declination + 360) % 360);
    }

    @Override
    public void onAccuracyChanged(Sensor sensor, int accuracy) {}
}
