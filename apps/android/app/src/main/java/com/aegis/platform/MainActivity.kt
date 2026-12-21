package com.aegis.platform

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import com.aegis.platform.database.LocalDatabase
import com.aegis.platform.hardware.AndroidHardwareLabManager
import com.aegis.platform.networking.ServerManager
import com.aegis.platform.ui.AegisPlatformApp
import java.io.File

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val db = LocalDatabase(applicationContext)
        val vaultFile = File(filesDir, "aegis_vault/vault.aegisenc")
        val hardwareLab = AndroidHardwareLabManager(applicationContext)
        val serverManager = ServerManager(applicationContext)

        setContent {
            AegisPlatformApp(
                db = db,
                vaultFile = vaultFile,
                hardwareLab = hardwareLab,
                serverManager = serverManager
            )
        }
    }
}
