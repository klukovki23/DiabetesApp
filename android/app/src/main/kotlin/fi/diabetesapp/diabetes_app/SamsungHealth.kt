package fi.diabetesapp.diabetes_app

import android.annotation.TargetApi
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.health.connect.AggregateRecordsRequest
import android.health.connect.AggregateRecordsResponse
import android.health.connect.HealthConnectException
import android.health.connect.HealthConnectManager
import android.health.connect.HealthPermissions
import android.health.connect.ReadRecordsRequestUsingFilters
import android.health.connect.ReadRecordsResponse
import android.health.connect.TimeInstantRangeFilter
import android.health.connect.datatypes.BloodPressureRecord
import android.health.connect.datatypes.DataOrigin
import android.health.connect.datatypes.ExerciseSessionRecord
import android.health.connect.datatypes.HeartRateRecord
import android.health.connect.datatypes.NutritionRecord
import android.health.connect.datatypes.Record
import android.health.connect.datatypes.StepsRecord
import android.os.Build
import android.os.Bundle
import android.os.OutcomeReceiver
import android.widget.ScrollView
import android.widget.TextView
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt

@TargetApi(Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
internal class SamsungHealth(private val context: Context, private val manager: HealthConnectManager) {
    private val source = DataOrigin.Builder().setPackageName("com.sec.android.app.shealth").build()

    val permissions = arrayOf(
        HealthPermissions.READ_HEART_RATE,
        HealthPermissions.READ_BLOOD_PRESSURE,
        HealthPermissions.READ_NUTRITION,
        HealthPermissions.READ_EXERCISE,
        HealthPermissions.READ_STEPS,
    )

    fun granted(permission: String) =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    fun readDay(date: LocalDate): Map<String, String?> {
        val zone = ZoneId.systemDefault()
        val start = date.atStartOfDay(zone).toInstant()
        val end = date.plusDays(1).atStartOfDay(zone).toInstant()
        val time = TimeInstantRangeFilter.Builder().setStartTime(start).setEndTime(end).build()
        val values = mutableMapOf<String, String?>()
        val decimal = DecimalFormat("0.#", DecimalFormatSymbols(Locale.forLanguageTag("fi-FI")))
        if (granted(HealthPermissions.READ_HEART_RATE)) {
            val latest = records(HeartRateRecord::class.java, time)
                .flatMap { it.samples }
                .filter { it.time >= start && it.time < end }
                .maxByOrNull { it.time }
            values["Pulssi"] = latest?.beatsPerMinute?.toString()
        }
        if (granted(HealthPermissions.READ_BLOOD_PRESSURE)) {
            val latest = records(BloodPressureRecord::class.java, time)
                .filter { it.time >= start && it.time < end }
                .maxByOrNull { it.time }
            values["Verenpaine"] = latest?.let {
                "${it.systolic.inMillimetersOfMercury.roundToInt()}/${it.diastolic.inMillimetersOfMercury.roundToInt()}"
            }
        }
        if (granted(HealthPermissions.READ_NUTRITION)) {
            val meals = records(NutritionRecord::class.java, time)
                .filter { it.startTime >= start && it.startTime < end }
            val carbs = meals.mapNotNull { it.totalCarbohydrate?.inGrams }
            values["Ateria"] = meals.takeIf { it.isNotEmpty() }?.let {
                if (it.size == 1) "1 ruokailumerkintä" else "${it.size} ruokailumerkintää"
            }
            values["Hiilihydraatit"] = carbs.takeIf { it.isNotEmpty() }?.let { decimal.format(it.sum()) }
        }
        if (granted(HealthPermissions.READ_EXERCISE)) {
            val sessions = records(ExerciseSessionRecord::class.java, time)
                .filter { it.startTime < end && it.endTime > start }
            val seconds = sessions.sumOf {
                Duration.between(maxOf(start, it.startTime), minOf(end, it.endTime)).seconds
            }
            val title = sessions.singleOrNull()?.title?.toString()?.takeIf { it.isNotBlank() }
            values["Liikuntalaji"] = sessions.takeIf { it.isNotEmpty() }?.let {
                title ?: if (it.size == 1) "1 harjoitus" else "${it.size} harjoitusta"
            }
            values["Kesto"] = sessions.takeIf { it.isNotEmpty() }?.let { decimal.format(seconds / 60.0) }
        }
        if (granted(HealthPermissions.READ_STEPS)) {
            values["Askeleet"] = totalSteps(time)?.toString()
        }
        return values
    }

    private fun totalSteps(time: TimeInstantRangeFilter): Long? {
        val metric = StepsRecord.STEPS_COUNT_TOTAL
        val request = AggregateRecordsRequest.Builder<Long>(time)
            .addAggregationType(metric)
            .addDataOriginsFilter(source)
            .build()
        val response = awaitHealthResult<AggregateRecordsResponse<Long>> { callback ->
            manager.aggregate(request, { it.run() }, callback)
        }
        return response.get(metric)
    }

    private fun <T : Record> records(type: Class<T>, time: TimeInstantRangeFilter): List<T> {
        val records = mutableListOf<T>()
        var token = -1L
        do {
            val builder = ReadRecordsRequestUsingFilters.Builder(type)
                .setTimeRangeFilter(time)
                .addDataOrigins(source)
            if (token != -1L) builder.setPageToken(token)
            val page = awaitHealthResult<ReadRecordsResponse<T>> { callback ->
                manager.readRecords(builder.build(), { it.run() }, callback)
            }
            records += page.records
            token = page.nextPageToken
        } while (token != -1L)
        return records
    }

    private fun <T> awaitHealthResult(request: (OutcomeReceiver<T, HealthConnectException>) -> Unit): T {
        val pending = CompletableFuture<T>()
        request(object : OutcomeReceiver<T, HealthConnectException> {
            override fun onResult(result: T) {
                pending.complete(result)
            }
            override fun onError(error: HealthConnectException) {
                pending.completeExceptionally(error)
            }
        })
        return pending.get(10, TimeUnit.SECONDS)
    }
}

class HealthPrivacyActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val padding = (24 * resources.displayMetrics.density).roundToInt()
        val information = TextView(this).apply {
            text = "Samsung Health ja GlucoseBuddy\n\n" +
                "Päiväkirja lukee luvallasi valitun päivän sykkeen, verenpaineen, ruokailutiedot " +
                "sekä askeleet ja liikuntakerrat, jotka Samsung Health on tallentanut Health Connectiin. " +
                "Tuodut tiedot tallennetaan tälle laitteelle. Ne sisältyvät päiväkirjan " +
                "JSON-tiedostoon, jos valitset Jaa tiedot. Voit perua luvat Health Connectin asetuksissa."
            textSize = 17f
            setPadding(padding, padding, padding, padding)
        }
        setContentView(ScrollView(this).apply { addView(information) })
    }
}
