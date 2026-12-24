package com.carriez.flutter_hbb

import androidx.core.content.FileProvider

/** SKY: hands the downloaded update (cache/sky_update) to the system installer. A class of our own, so it does not
 * clash with a FileProvider of a plugin. */
class SkyFileProvider : FileProvider()
