package com.alexmercerind.media_kit_video;

import android.content.Context;
import android.graphics.Color;
import android.view.Gravity;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.widget.FrameLayout;

import androidx.annotation.NonNull;

/**
 * Trivue : l'image a sa propre couche, sous l'interface. La puce la remet à
 * l'écran sans que Flutter la recopie, à la cadence et à la définition de la
 * télé.
 */
public final class VideoLayer extends FrameLayout {
    /** Couche de l'activité, si elle en a une. Lue et changée sur le fil principal. */
    static VideoLayer current;

    public VideoLayer(@NonNull Context context) {
        super(context);
        // Les bandes noires autour de l'image.
        setBackgroundColor(Color.BLACK);
        setVisibility(GONE);
    }

    @Override
    protected void onAttachedToWindow() {
        super.onAttachedToWindow();
        current = this;
    }

    @Override
    protected void onDetachedFromWindow() {
        super.onDetachedFromWindow();
        if (current == this) current = null;
    }

    /** Numéro de texture annoncé à Dart : il n'y en a pas. */
    private static final int NO_TEXTURE = -1;

    static final class LayerOutput implements Output, SurfaceHolder.Callback {
        private final VideoLayer layer;
        private final TextureUpdateCallback callback;
        private final Picture picture;
        private long wid = 0;

        LayerOutput(VideoLayer layer, TextureUpdateCallback callback) {
            this.layer = layer;
            this.callback = callback;
            picture = new Picture(layer.getContext());
            picture.getHolder().addCallback(this);
            layer.addView(picture, new LayoutParams(
                    LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT, Gravity.CENTER));
            layer.setVisibility(VISIBLE);
        }

        @Override
        public void setSurfaceSize(int width, int height) {
            picture.setShape(width, height);
        }

        @Override
        public void dispose() {
            // Retirer la vue détruit sa surface, donc avertit mpv.
            layer.removeView(picture);
            picture.getHolder().removeCallback(this);
            release();
            if (layer.getChildCount() == 0) layer.setVisibility(GONE);
        }

        @Override
        public void surfaceCreated(@NonNull SurfaceHolder holder) {
            release();
            wid = VideoOutput.newGlobalObjectRef(holder.getSurface());
            announce();
        }

        @Override
        public void surfaceChanged(@NonNull SurfaceHolder holder, int format, int width, int height) {
        }

        @Override
        public void surfaceDestroyed(@NonNull SurfaceHolder holder) {
            release();
            announce();
        }

        private void announce() {
            callback.onTextureUpdate(NO_TEXTURE, wid, picture.getWidth(), picture.getHeight());
        }

        private void release() {
            if (wid != 0) VideoOutput.deleteLater(wid);
            wid = 0;
        }
    }

    /** L'image entière, la plus grande possible. */
    private static final class Picture extends SurfaceView {
        private int shapeWidth = 0;
        private int shapeHeight = 0;

        Picture(Context context) {
            super(context);
        }

        void setShape(int width, int height) {
            shapeWidth = width;
            shapeHeight = height;
            requestLayout();
        }

        @Override
        protected void onMeasure(int widthSpec, int heightSpec) {
            int width = MeasureSpec.getSize(widthSpec);
            int height = MeasureSpec.getSize(heightSpec);
            if (shapeWidth > 0 && shapeHeight > 0) {
                final long wide = (long) width * shapeHeight;
                final long tall = (long) height * shapeWidth;
                if (wide > tall) {
                    width = Math.round((float) tall / shapeHeight);
                } else {
                    height = Math.round((float) wide / shapeWidth);
                }
            }
            setMeasuredDimension(width, height);
        }
    }
}
