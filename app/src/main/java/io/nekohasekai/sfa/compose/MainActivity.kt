package io.nekohasekai.sfa.compose

import android.Manifest
import android.annotation.SuppressLint
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.Bundle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.lifecycle.lifecycleScope
import io.nekohasekai.sfa.Application
import io.nekohasekai.sfa.bg.BoxService
import io.nekohasekai.sfa.bg.ServiceConnection
import io.nekohasekai.sfa.bg.ServiceNotification
import io.nekohasekai.sfa.constant.Alert
import io.nekohasekai.sfa.constant.ServiceMode
import io.nekohasekai.sfa.constant.Status
import io.nekohasekai.sfa.compose.theme.SFATheme
import io.nekohasekai.sfa.database.Settings
import io.nekohasekai.sfa.ktx.hasPermission
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class MainActivity :
    AppCompatActivity(),
    ServiceConnection.Callback {

    private val connection = ServiceConnection(this, this)
    private var currentServiceStatus by mutableStateOf(Status.Stopped)
    private var currentAlert by mutableStateOf<Pair<Alert, String?>?>(null)

    private val notificationPermissionLauncher =
        registerForActivityResult(
            ActivityResultContracts.RequestPermission(),
        ) { isGranted ->
            startService0()
        }

    private val prepareLauncher =
        registerForActivityResult(
            ActivityResultContracts.StartActivityForResult(),
        ) { result ->
            if (result.resultCode == RESULT_OK) {
                startService0()
            } else {
                currentAlert = Pair(Alert.RequestVPNPermission, null)
            }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        connection.reconnect()
        setContent {
            SFATheme {
                MainScreen(
                    status = currentServiceStatus,
                    onToggle = {
                        if (currentServiceStatus == Status.Started) {
                            BoxService.stop()
                        } else {
                            startService()
                        }
                    },
                )
            }
        }
    }

    @SuppressLint("NewApi")
    fun startService() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !ServiceNotification.checkPermission()
        ) {
            notificationPermissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
            return
        }
        startService0()
    }

    private fun startService0() {
        lifecycleScope.launch(Dispatchers.IO) {
            Settings.serviceMode = ServiceMode.VPN
            if (prepare()) return@launch
            val intent = Intent(Application.application, Settings.serviceClass())
            ContextCompat.startForegroundService(this@MainActivity, intent)
        }
    }

    private fun prepare(): Boolean {
        val intent = VpnService.prepare(this)
        if (intent != null) {
            prepareLauncher.launch(intent)
            return true
        }
        return false
    }

    override fun onServiceStatus(status: Status) {
        currentServiceStatus = status
    }

    override fun onServiceAlert(type: Alert, message: String?) {
        currentAlert = Pair(type, message)
    }
}

@Composable
fun MainScreen(
    status: Status,
    onToggle: () -> Unit,
) {
    val isConnected = status == Status.Started
    val isConnecting = status == Status.Starting

    val statusColor = when {
        isConnected -> Color(0xFF4CAF50)
        isConnecting -> Color(0xFFFFC107)
        else -> Color(0xFFF44336)
    }
    val statusText = when {
        isConnected -> "已连接"
        isConnecting -> "连接中..."
        else -> "未连接"
    }

    Surface(
        modifier = Modifier.fillMaxSize(),
        color = MaterialTheme.colorScheme.background,
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            // Status indicator
            Text(
                text = statusText,
                fontSize = 24.sp,
                fontWeight = FontWeight.Bold,
                color = statusColor,
            )

            Spacer(modifier = Modifier.height(48.dp))

            // Big connect/disconnect button
            Button(
                onClick = onToggle,
                modifier = Modifier
                    .size(160.dp)
                    .background(statusColor, CircleShape),
                shape = CircleShape,
                colors = ButtonDefaults.buttonColors(
                    containerColor = statusColor,
                ),
                enabled = !isConnecting,
            ) {
                if (isConnecting) {
                    CircularProgressIndicator(
                        color = Color.White,
                        modifier = Modifier.size(48.dp),
                    )
                } else {
                    Text(
                        text = if (isConnected) "断开" else "连接",
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                    )
                }
            }

            Spacer(modifier = Modifier.height(32.dp))

            Text(
                text = "新加坡代理",
                fontSize = 14.sp,
                color = Color.Gray,
            )
        }
    }
}
