/**
 * This file is a part of media_kit (https://github.com/media-kit/media-kit).
 * <p>
 * Copyright © 2021 & onwards, Hitesh Kumar Saini <saini123hitesh@gmail.com>.
 * All rights reserved.
 * Use of this source code is governed by MIT license that can be found in the LICENSE file.
 */
package com.alexmercerind.media_kit_video;

import android.media.MediaCodecInfo;
import android.media.MediaCodecList;

import io.flutter.Log;


public abstract class Utils {
    private static final String TAG = "Utils";

    public static boolean isEmulator() {
        try {
            // Trivue : la puce simulée de Google, qui bloque mpv. La liste
            // d'origine prenait aussi de vrais boîtiers « generic ».
            for (MediaCodecInfo codec : new MediaCodecList(MediaCodecList.REGULAR_CODECS).getCodecInfos()) {
                if (!codec.isEncoder() && codec.getName().contains("goldfish")) {
                    return true;
                }
            }
        } catch (Throwable e) {
            Log.e(TAG, "isEmulator", e);
        }
        return false;
    }
}
