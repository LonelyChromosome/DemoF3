package vn.edu.phenikaa.better_phenikaa_schedule

import java.util.concurrent.atomic.AtomicBoolean

/// Process-wide lease shared by foreground Flutter sync, WorkManager and
/// widget-triggered native sync. Exactly one QLDT transport may run at a time.
internal object QldtNativeSyncGate {
    private val active = AtomicBoolean(false)

    fun acquire(): Boolean = active.compareAndSet(false, true)

    fun release() {
        active.set(false)
    }
}
