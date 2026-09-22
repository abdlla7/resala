// ─────────────────────────────────────────────────────────────────────────────
// Root Android build file.
//
// Plugin declarations live in settings.gradle.kts (pluginManagement block).
// All app-specific configuration (android { }, flutter { }, signing) lives in
// android/app/build.gradle.kts — NOT here.
// ─────────────────────────────────────────────────────────────────────────────

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Redirect build outputs to the Flutter project's top-level build directory
// so `flutter clean` removes them all in one step.
val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}