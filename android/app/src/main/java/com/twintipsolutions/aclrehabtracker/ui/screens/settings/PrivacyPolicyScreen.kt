package com.twintipsolutions.aclrehabtracker.ui.screens.settings

import com.twintipsolutions.aclrehabtracker.R
import androidx.compose.ui.res.stringResource
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.twintipsolutions.aclrehabtracker.ui.theme.AppColors

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PrivacyPolicyScreen(onBack: () -> Unit = {}) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.privacy_policy)) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(
                            Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = stringResource(R.string.common_back)
                        )
                    }
                },
                windowInsets = WindowInsets(0),
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = AppColors.Background,
                    titleContentColor = AppColors.Text,
                    navigationIconContentColor = AppColors.Text
                )
            )
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .background(AppColors.Background)
                .padding(innerPadding)
                .verticalScroll(rememberScrollState())
                .padding(24.dp)
        ) {
            Text(
                text = stringResource(R.string.privacy_last_updated),
                fontSize = 12.sp,
                color = AppColors.TextSecondary
            )

            Spacer(modifier = Modifier.height(20.dp))

            PolicySection(
                title = stringResource(R.string.privacy_collect_title),
                body = stringResource(R.string.privacy_collect_body)
            )

            PolicySection(
                title = stringResource(R.string.privacy_storage_title),
                body = stringResource(R.string.privacy_storage_body)
            )

            PolicySection(
                title = stringResource(R.string.privacy_ai_title),
                body = stringResource(R.string.privacy_ai_body)
            )

            PolicySection(
                title = stringResource(R.string.privacy_analytics_title),
                body = stringResource(R.string.privacy_analytics_body)
            )

            PolicySection(
                title = stringResource(R.string.privacy_sharing_title),
                body = stringResource(R.string.privacy_sharing_body)
            )

            PolicySection(
                title = stringResource(R.string.privacy_deletion_title),
                body = stringResource(R.string.privacy_deletion_body)
            )

            PolicySection(
                title = stringResource(R.string.privacy_contact_title),
                body = stringResource(R.string.privacy_contact_body)
            )
        }
    }
}

@Composable
private fun PolicySection(title: String, body: String) {
    Text(
        text = title,
        fontSize = 17.sp,
        fontWeight = FontWeight.SemiBold,
        color = AppColors.Text
    )
    Spacer(modifier = Modifier.height(8.dp))
    Text(
        text = body,
        fontSize = 17.sp,
        color = AppColors.TextSecondary,
        lineHeight = 24.sp
    )
    Spacer(modifier = Modifier.height(20.dp))
}
