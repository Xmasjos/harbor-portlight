import QtQuick 2.6

ShaderEffect {
    property variant source
    fragmentShader: "uniform lowp float qt_Opacity;"
                    + "uniform sampler2D source;"
                    + "varying highp vec2 qt_TexCoord0;"
                    + "void main() {"
                    + "lowp vec4 pixel = texture2D(source, qt_TexCoord0);"
                    + "gl_FragColor = vec4(vec3(pixel.a) - pixel.rgb, pixel.a) * qt_Opacity;"
                    + "}"
}
