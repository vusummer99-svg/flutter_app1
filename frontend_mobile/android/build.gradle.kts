allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val isNonAsciiPath = rootDir.canonicalPath.any { it.code >= 128 }

val newBuildDir: Directory = if (isNonAsciiPath) {
    val sysTemp = System.getProperty("java.io.tmpdir")
        ?.takeIf { it.isNotBlank() && it.all { ch -> ch.code < 128 } }
        ?: if (System.getProperty("os.name").lowercase().contains("win")) "C:/temp" else "/tmp"
    val safeDir = File(sysTemp, "flutter_build_${Integer.toHexString(rootDir.canonicalPath.hashCode())}")
    safeDir.mkdirs()
    rootProject.layout.projectDirectory.dir(safeDir.absolutePath)
} else {
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
}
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
