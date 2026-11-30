package com.twintipsolutions.aclrehabtracker.data.model

import androidx.annotation.StringRes
import com.google.firebase.Timestamp
import com.twintipsolutions.aclrehabtracker.R
import java.util.Date

enum class KneeSide(@StringRes val labelRes: Int) {
    LEFT(R.string.knee_left),
    RIGHT(R.string.knee_right);

    companion object {
        fun fromString(value: String): KneeSide {
            return when (value.lowercase()) {
                "left" -> LEFT
                "right" -> RIGHT
                else -> LEFT
            }
        }
    }
}

/** `firestoreValue` is what is stored and sent; only the two resources are shown, in the phone's language. */
enum class InjuryType(@StringRes val labelRes: Int, val firestoreValue: String, @StringRes val descriptionRes: Int) {
    ACL_ONLY(R.string.injury_acl_only, "acl_only", R.string.injury_acl_only_desc),
    ACL_MENISCUS(R.string.injury_acl_meniscus, "acl_meniscus", R.string.injury_acl_meniscus_desc),
    ACL_MCL(R.string.injury_acl_mcl, "acl_mcl", R.string.injury_acl_mcl_desc),
    ACL_MENISCUS_MCL(R.string.injury_acl_meniscus_mcl, "acl_meniscus_mcl", R.string.injury_acl_meniscus_mcl_desc),
    OTHER(R.string.injury_other, "other", R.string.injury_other_desc);

    companion object {
        fun fromString(value: String): InjuryType {
            return entries.find { it.firestoreValue == value } ?: ACL_ONLY
        }
    }
}

data class UserProfile(
    val id: String = "",
    val name: String = "",
    val surgeryDate: Date? = null,
    val injuredKnee: KneeSide = KneeSide.LEFT,
    val injuryType: InjuryType = InjuryType.ACL_ONLY,
    val createdAt: Date = Date()
) {
    companion object {
        fun fromFirestore(id: String, data: Map<String, Any?>): UserProfile {
            return UserProfile(
                id = id,
                name = data["name"] as? String ?: data["displayName"] as? String ?: "",
                surgeryDate = (data["surgeryDate"] as? Timestamp)?.toDate(),
                injuredKnee = KneeSide.fromString(data["injuredKnee"] as? String ?: "left"),
                injuryType = InjuryType.fromString(data["injuryType"] as? String ?: "acl_only"),
                createdAt = (data["createdAt"] as? Timestamp)?.toDate() ?: Date()
            )
        }
    }

    fun toFirestore(): Map<String, Any?> {
        return mapOf(
            "name" to name,
            "surgeryDate" to surgeryDate?.let { Timestamp(it) },
            "injuredKnee" to injuredKnee.name.lowercase(),
            "injuryType" to injuryType.firestoreValue,
            "createdAt" to Timestamp(createdAt)
        )
    }
}
