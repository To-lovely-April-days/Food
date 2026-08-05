allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// 兼容老插件 + 新 androidx 在 AGP 8/9 上构建：
//  1) 给缺失的插件补 namespace（从其 AndroidManifest 的 package 读取，保证 R 类包名正确）
//  2) 把所有模块 compileSdk 提到 36（image_picker 等新依赖要求 36）
subprojects {
    afterEvaluate {
        if (project.hasProperty("android")) {
            val androidExt = project.property("android")!!
            // namespace（仅当缺失时，app 已有会自动跳过）
            try {
                val getNs = androidExt.javaClass.getMethod("getNamespace")
                if (getNs.invoke(androidExt) == null) {
                    val manifest = project.file("src/main/AndroidManifest.xml")
                    var ns: String? = null
                    if (manifest.exists()) {
                        ns = Regex("package=\"([^\"]+)\"")
                            .find(manifest.readText())?.groupValues?.get(1)
                    }
                    if (ns.isNullOrBlank()) ns = "com.fix.${project.name.replace("-", "_")}"
                    androidExt.javaClass
                        .getMethod("setNamespace", String::class.java)
                        .invoke(androidExt, ns)
                }
            } catch (_: Exception) {
            }
            // compileSdk -> 36（所有模块，含 app）
            try {
                androidExt.javaClass
                    .getMethod("setCompileSdk", Int::class.javaObjectType)
                    .invoke(androidExt, 36)
            } catch (_: Exception) {
                try {
                    androidExt.javaClass
                        .getMethod("compileSdkVersion", Int::class.javaPrimitiveType)
                        .invoke(androidExt, 36)
                } catch (_: Exception) {
                }
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
