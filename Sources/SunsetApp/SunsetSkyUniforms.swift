import CoreGraphics
import SunsetShellModel

/// `SkyUniforms` of `App/SunsetSky.metal`, field for field: three pairs, eight numbers, a pair, seven preset numbers
/// (96 bytes in both: Metal's `pad` closes its struct, this one's stride is 8-byte aligned).
struct SunsetSkyUniforms {
    var frameOrigin: SIMD2<Float>
    var frameSize: SIMD2<Float>
    var sun: SIMD2<Float>
    var skyOpacity: Float
    var sunOpacity: Float
    var sunDefocus: Float
    var elevation: Float
    var horizon: Float
    var time: Float
    var headroom: Float
    var scale: Float
    var sunAspect: SIMD2<Float>
    var pale: Float
    var burn: Float
    var airy: Float
    var exposure: Float
    var day: Float
    var gold: Float
    var night: Float

    init(_ sky: SunsetSkyFrame, time: Double, headroom: CGFloat, scale: CGFloat) {
        frameOrigin = SIMD2(Float(sky.frame.minX), Float(sky.frame.minY))
        frameSize = SIMD2(Float(sky.frame.width), Float(sky.frame.height))
        sun = SIMD2(Float(sky.sun.x), Float(sky.sun.y))
        skyOpacity = Float(sky.skyOpacity)
        sunOpacity = Float(sky.sunOpacity)
        sunDefocus = Float(sky.sunDefocus)
        elevation = Float(sky.elevation)
        horizon = Float(sky.horizon)
        self.time = Float(time)
        self.headroom = Float(headroom)
        self.scale = Float(scale)
        sunAspect = SIMD2(Float(sky.sunAspect.width), Float(sky.sunAspect.height))
        pale = Float(sky.preset.pale)
        burn = Float(sky.preset.burn)
        airy = Float(sky.preset.airy)
        exposure = Float(sky.preset.exposure)
        day = Float(sky.preset.day)
        gold = Float(sky.preset.gold)
        night = Float(sky.preset.night)
    }
}
