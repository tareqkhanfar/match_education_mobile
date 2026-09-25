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
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// Plugins declare their own compileSdk, and some already target API 37, which
// this SDK installation cannot resolve (see android/app/build.gradle.kts).
// Hold every Android subproject to the newest platform actually present.
subprojects {
    plugins.withId("com.android.library") {
        extensions.configure<com.android.build.gradle.LibraryExtension> {
            compileSdk = 36
        }
    }
}

// Some plugins (file_picker 8.x) set compileSdk inside their own android {}
// block, which runs after the hook above and puts it back to 34 — below what
// flutter_plugin_android_lifecycle requires. Pin it again once each plugin
// project has been evaluated.
subprojects {
    val pin = { p: Project ->
        p.extensions.findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.compileSdk = 36
    }
    if (state.executed) pin(this) else afterEvaluate { pin(this) }
}
