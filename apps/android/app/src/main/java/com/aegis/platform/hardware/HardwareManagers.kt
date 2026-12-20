package com.aegis.platform.hardware

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.content.Context
import android.nfc.NfcAdapter
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

data class BlePeer(
    val address: String,
    val name: String,
    val rssi: Int,
    val isBitChatCompatible: Boolean
)

data class BitChatMessage(
    val id: String,
    val senderName: String,
    val body: String,
    val isEncrypted: Boolean = true
)

class AndroidHardwareLabManager(private val context: Context) {
    private val _bleStatus = MutableStateFlow("Ready")
    val bleStatus: StateFlow<String> = _bleStatus.asStateFlow()

    private val _peers = MutableStateFlow<List<BlePeer>>(emptyList())
    val peers: StateFlow<List<BlePeer>> = _peers.asStateFlow()

    private val _messages = MutableStateFlow<List<BitChatMessage>>(emptyList())
    val messages: StateFlow<List<BitChatMessage>> = _messages.asStateFlow()

    private val bluetoothManager = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
    private val adapter: BluetoothAdapter? = bluetoothManager?.adapter
    private val nfcAdapter: NfcAdapter? = NfcAdapter.getDefaultAdapter(context)

    val isNfcAvailable: Boolean get() = nfcAdapter != null
    val isNfcEnabled: Boolean get() = nfcAdapter?.isEnabled == true

    private val scanCallback = object : ScanCallback() {
        @SuppressLint("MissingPermission")
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            val device = result.device ?: return
            val addr = device.address ?: return
            val name = runCatching { device.name }.getOrNull() ?: "Unknown BLE"
            val peer = BlePeer(addr, name, result.rssi, false)
            _peers.value = (_peers.value.filterNot { it.address == addr } + peer)
        }
    }

    @SuppressLint("MissingPermission")
    fun startBleScan() {
        val scanner = adapter?.bluetoothLeScanner
        if (scanner == null || adapter?.isEnabled != true) {
            _bleStatus.value = "Bluetooth unavailable or disabled"
            return
        }
        runCatching {
            scanner.startScan(scanCallback)
            _bleStatus.value = "Scanning BLE peers..."
        }.onFailure {
            _bleStatus.value = "Grant BLUETOOTH_SCAN permission: ${it.message}"
        }
    }

    @SuppressLint("MissingPermission")
    fun stopBleScan() {
        runCatching { adapter?.bluetoothLeScanner?.stopScan(scanCallback) }
        _bleStatus.value = "Stopped"
    }

    fun sendLocalMeshMessage(text: String) {
        val msg = BitChatMessage(
            id = java.util.UUID.randomUUID().toString(),
            senderName = "This Android Device",
            body = text,
            isEncrypted = true
        )
        _messages.value = _messages.value + msg
    }
}
