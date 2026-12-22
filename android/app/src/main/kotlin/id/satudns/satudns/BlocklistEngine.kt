package id.satudns.satudns

data class FilterRules(
    val blockMalware: Boolean = true,
    val blockAds: Boolean = true,
    val blockAdult: Boolean = false,
    val customDomains: Set<String> = emptySet(),
)

object BlocklistEngine {
    private val malwareDomains = setOf(
        "malware-test.badssl.com",
        "eicar.org",
        "phishing-example.com",
        "ransomware-tracker.net",
        "cryptominer.example",
        "evil-payload.test",
    )

    private val adDomains = setOf(
        "doubleclick.net",
        "googlesyndication.com",
        "googleadservices.com",
        "adservice.google.com",
        "analytics.tiktok.com",
        "ads.youtube.com",
        "ads.facebook.com",
        "pixel.facebook.com",
        "telemetry.microsoft.com",
        "scorecardresearch.com",
        "taboola.com",
        "outbrain.com",
        "criteo.com",
        "adnxs.com",
        "moatads.com",
    )

    private val adultDomains = setOf(
        "adult-example.xxx",
        "nsfw-demo.test",
        "porn-example.com",
    )

    fun match(domain: String, rules: FilterRules): String? {
        val clean = domain.trim().lowercase().trimEnd('.')
        if (clean.isEmpty()) return null
        if (matchesSet(clean, rules.customDomains)) return "custom"
        if (rules.blockMalware && matchesSet(clean, malwareDomains)) return "malware"
        if (rules.blockAds && matchesSet(clean, adDomains)) return "ads"
        if (rules.blockAdult && matchesSet(clean, adultDomains)) return "adult"
        return null
    }

    private fun matchesSet(domain: String, set: Set<String>): Boolean {
        for (rule in set) {
            val r = rule.trim().lowercase().trimEnd('.')
            if (r.isNotEmpty() && (domain == r || domain.endsWith(".$r"))) {
                return true
            }
        }
        return false
    }
}
