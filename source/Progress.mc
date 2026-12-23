import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.UserProfile;
import Toybox.Attention;

class Progress {
    function initialize() {
        mUserFTP = $.getUserFtp();
    }

    hidden var mProgressFieldValues as Array<Float or Number> = new Array<
        Float or Number
    >[$.FieldTypeCount];
    function updateProgressFieldValues(info as Activity.Info) as Void {
        for (var i = 0; i < $.FieldTypeCount; i++) {
            var fieldType = i as FieldType;
            mProgressFieldValues[i] = getValueForField(info, fieldType);
        }

        updateNutritionAlerts();
    }

    hidden function updateNutritionAlerts() as Void {
        if ($.gAlertCaloriesWindow > 20) {
            var calories = (getProgressFieldValue(FTCalories) as Numeric).toNumber();
            var calorieWindow = $.gAlertCaloriesWindow;
            var currentWindow = calories / calorieWindow;
            var currentRemainder = calories % calorieWindow;
            if (
                currentRemainder >= calorieWindow - 10 &&
                currentWindow != mLastAlertedCaloriesWindow
            ) {
                mAlertCaloriesActive = true;
                mAlertCaloriesStartTime = System.getTimer();
                mLastAlertedCaloriesWindow = currentWindow;
                if ($.gAlertCaloriesSound) {
                    triggerNutritionAlert();
                }
            }
        }

        if ($.gAlertTimeElapsedWindow > 0) {
            var elapsedTime = (
                getProgressFieldValue(FTMinutesElapsed) as Numeric
            ).toNumber();
            var timeWindow = $.gAlertTimeElapsedWindow;
            var currentWindow = elapsedTime / timeWindow;
            var shouldAlert =
                timeWindow > 2
                    ? elapsedTime % timeWindow >= timeWindow - 2
                    : elapsedTime > 0;
            if (shouldAlert && currentWindow != mLastAlertedTimeWindow) {
                mAlertTimeElapsedActive = true;
                mAlertTimeElapsedStartTime = System.getTimer();
                mLastAlertedTimeWindow = currentWindow;
                if ($.gAlertTimeElapsedSound) {
                    triggerNutritionAlert();
                }
            }
        }
    }

    function getProgressFieldValue(fieldType as FieldType) as Float or Number {
        if (fieldType < 0 || fieldType >= $.FieldTypeCount) {
            return 0.0f;
        }
        var value = mProgressFieldValues[fieldType];
        if (value == null) {
            return 0.0f;
        }
        return value;
    }

    function getProgressForField(
        info as Activity.Info,
        fieldType as FieldType
    ) as Float {
        switch (fieldType) {
            // Distance related fields
            case FTDistance:
            case FTDistanceToDestination:
            case FTDistanceToNext:
            case FTDistanceOrNavDestination:
                return getProgressForDistance(info, fieldType);
            // heart rate related fields
            case FTAverageHeartRateZone:
            case FTHeartRateZone:
                return getProgressForHeartRate(info, fieldType);
        }

        // Other fields

        switch (fieldType) {
            case FTUnknown:
                return 0.0f;
            case FTCalories:
                var calories = (getProgressFieldValue(fieldType) as Numeric).toNumber();
                if ($.gAlertCaloriesWindow > 20) {
                    // Every x calories burned, the remainder resets the bar to 0%
                    // giving you a visual countdown to your next energy gel/bar
                    return (
                        (calories % $.gAlertCaloriesWindow) /
                        $.gAlertCaloriesWindow.toFloat()
                    );
                }
                if ($.gTargetCalories == 0) {
                    return 0.0f;
                }
                return calories / $.gTargetCalories.toFloat();
            case FTPower:
                if ($.gTargetPower == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetPower.toFloat()
                );
            case FTAveragePower:
                if ($.gTargetAveragePower == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetAveragePower.toFloat()
                );
            case FTSpeed:
                if ($.gTargetSpeed == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetSpeed.toFloat()
                );
            case FTAverageSpeed:
                if ($.gTargetAverageSpeed == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetAverageSpeed.toFloat()
                );
            case FTAverageCadence:
                if ($.gTargetAverageCadence == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetAverageCadence.toFloat()
                );
            case FTCadence:
                if ($.gTargetCadence == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetCadence.toFloat()
                );
            case FTNormalizedPower:
                if ($.gTargetNormalizedPower == 0) {
                    return 0.0f;
                }
                return mNormalizedPower / $.gTargetNormalizedPower.toFloat();
            case FTTotalAscent:
                if ($.gTargetTotalAscent == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetTotalAscent.toFloat()
                );
            case FTTotalDescent:
                if ($.gTargetTotalDescent == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetTotalDescent.toFloat()
                );

            case FTWork:
                if ($.gTargetTotalWork == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetTotalWork.toFloat()
                );
            case FTMinutesElapsed:
                // value already converted to minutes in getValueForField
                var elapsedTime = (
                    getProgressFieldValue(fieldType) as Numeric
                ).toNumber();
                if ($.gAlertTimeElapsedWindow > 0) {
                    // Every x minutes elapsed, the remainder resets the bar to 0%
                    // giving you a visual countdown to your next energy gel/bar
                    return (
                        (elapsedTime % $.gAlertTimeElapsedWindow) /
                        $.gAlertTimeElapsedWindow.toFloat()
                    );
                }
                if ($.gTargetMinutesElapsed == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(fieldType) as Numeric).toFloat() /
                    $.gTargetMinutesElapsed.toFloat()
                );
            case FTIntensityFactor:
                if ($.gTargetIntensityFactor == 0) {
                    return 0.0f;
                }
                return (
                    getIntensityFactor() / $.gTargetIntensityFactor.toFloat()
                );
            case FTTrainingStressScore:
                if ($.gTargetTrainingStressScore == 0) {
                    return 0.0f;
                }
                return (
                    (getProgressFieldValue(FTTrainingStressScore) as Numeric).toFloat() /
                    $.gTargetTrainingStressScore.toFloat()
                );
            // getTrainingStressScore(
            //     $.getActivityValue(info, :elapsedTime, 0) as Number
            // ) / $.gTargetTrainingStressScore.toFloat()
            // );
            default:
                $.logInfo([
                    "getProgressForField Unknown field type:",
                    fieldType,
                ]);
                return 0.0f;
        }
    }

    // Target values based on target heart rate zone, which is set by the user in the settings menu
    // Returns a smooth float from 0.0 to 1.0+ representing progress *inside* a targeted zone
    hidden function getProgressForHeartRate(
        info as Info,
        fieldType as FieldType
    ) as Float {
        switch (fieldType) {
            case FTAverageHeartRateZone:
                return $.gHeartRate.calculateZoneProgress(
                    $.getActivityValue(info, :averageHeartRate, 0) as Number,
                    $.gTargetAverageHeartRateZone
                );
            case FTHeartRateZone:
                return $.gHeartRate.calculateZoneProgress(
                    $.getActivityValue(info, :currentHeartRate, 0) as Number,
                    $.gTargetHeartRateZone
                );
            default:
                $.logInfo([
                    "getProgressForHeartRate Unknown field type:",
                    fieldType,
                ]);
                return 0.0f;
        }
    }

    // Target values for each field type, based on user settings or calculated from active course data (e.g., distance to destination)
    hidden function getProgressForDistance(
        info as Info,
        fieldType as FieldType
    ) as Float {
        var targetValue = 0.0f;
        var elapsedDistance =
            $.getActivityValue(info, :elapsedDistance, 0.0f) as Float; // in meters

        switch (fieldType) {
            case FTDistance:
                // Target is in kilometers, but Connect IQ distance is in meters
                targetValue = $.gTargetDistance * 1000.0f; // convert to meters
                break;
            case FTDistanceToDestination:
                return calculateDistanceToDestinationProgress(info);
            case FTDistanceToNext:
                return calculateDistanceToNextProgress(info);
            case FTDistanceOrNavDestination:
                var progressToDestination =
                    calculateDistanceToDestinationProgress(info);
                if (progressToDestination > 0) {
                    return progressToDestination;
                }
                targetValue = $.gTargetDistance * 1000.0f; // convert to meters
                break;
        }

        if (targetValue == 0) {
            return 0.0f;
        }
        return elapsedDistance / targetValue.toFloat();
    }

    hidden var mNormalizedPower as Number = 0;
    function setNormalizedPower(np as Number) as Void {
        mNormalizedPower = np;
    }

    hidden var mUserFTP as Number = 0;
    function setFTP(ftp as Number) as Void {
        mUserFTP = ftp;
    }

    function getIntensityFactor() as Float {
        if (mUserFTP == 0) {
            return 0.0f;
        }
        return mNormalizedPower / mUserFTP.toFloat();
    }

    // return $.getActivityValue(a_info, :timerTime, 0) as Number;
    function getTrainingStressScore(timerTime as Number) as Float {
        if (mUserFTP == 0) {
            return 0.0f;
        }
        // TSS = (sec × NP × IF) / (FTP × 3600) × 100
        var seconds = timerTime / 1000.0;
        var fraction = mUserFTP.toFloat() * 3600.0f;
        if (fraction == 0) {
            return 0.0f;
        }

        return (
            ((seconds * mNormalizedPower * getIntensityFactor()) / fraction) *
            100.0f
        );
    }

    private var mMaxNavDistances as Array<Float> = [0.0f, 0.0f];

    hidden function calculateNavProgress(
        info as Activity.Info,
        symbol as Symbol,
        slot as Number
    ) as Float {
        var currentDistance =
            $.getActivityValue(info, symbol, 0.0f) as Float;

        if (currentDistance == null || currentDistance == 0.0f) {
            mMaxNavDistances[slot] = 0.0f;
            return 0.0f;
        }

        if (currentDistance > mMaxNavDistances[slot]) {
            mMaxNavDistances[slot] = currentDistance;
        }

        if (mMaxNavDistances[slot] <= 0.0f) {
            return 0.0f;
        }

        var progress =
            (mMaxNavDistances[slot] - currentDistance) /
            mMaxNavDistances[slot];

        if (progress < 0.0f) {
            progress = 0.0f;
        }
        if (progress > 1.0f) {
            progress = 1.0f;
        }

        return progress;
    }

    function calculateDistanceToDestinationProgress(
        info as Activity.Info
    ) as Float {
        return calculateNavProgress(info, :distanceToDestination, 0);
    }

    function calculateDistanceToNextProgress(info as Activity.Info) as Float {
        return calculateNavProgress(info, :distanceToNextPoint, 1);
    }

    // These values are null when activity is paused, so we cache them to avoid a sudden jump in the progress bar when paused
    hidden var mCachedAverageSpeed as Float = 0.0f;
    hidden var mCachedAverageCadence as Number = 0;
    hidden var mCachedAveragePower as Number = 0;

    function getValueForField(
        info as Activity.Info,
        fieldType as FieldType
    ) as Float or Number {
        switch (fieldType) {
            case FTDistance:
                return (
                    $.getActivityValue(info, :elapsedDistance, 0.0f) as Float
                );
            case FTDistanceToDestination:
                return (
                    $.getActivityValue(info, :distanceToDestination, 0.0f) as
                    Float
                );
            case FTDistanceToNext:
                return (
                    $.getActivityValue(info, :distanceToNextPoint, 0.0f) as
                    Float
                );
            case FTDistanceOrNavDestination:
                var distToDest =
                    $.getActivityValue(info, :distanceToDestination, 0.0f) as
                    Float;
                if (distToDest > 0.0f) {
                    return distToDest;
                } else {
                    return (
                        $.getActivityValue(info, :elapsedDistance, 0.0f) as
                        Float
                    );
                }
            case FTCalories:
                return $.getActivityValue(info, :calories, 0) as Number;
            case FTAverageHeartRateZone:
                return $.gHeartRate.calculateCurrentDecimalZone(
                    $.getActivityValue(info, :averageHeartRate, 0) as Number
                );
            case FTHeartRateZone:
                return $.gHeartRate.calculateCurrentDecimalZone(
                    $.getActivityValue(info, :currentHeartRate, 0) as Number
                );
            case FTPower:
                // Use the PowerPerSec class to get a smoothed power value over the last N seconds, where N is configurable by the user
                return $.gPowerPerSec.getLastComputedPower();
            // return $.getActivityValue(info, :currentPower, 0) as Number;
            case FTAveragePower:
                var avgPower =
                    $.getActivityValue(info, :averagePower, 0) as Number;
                if (avgPower > 0) {
                    mCachedAveragePower = avgPower;
                }
                return mCachedAveragePower;
            case FTSpeed:
                return (
                    ($.getActivityValue(info, :currentSpeed, 0) as Float) * 3.6f
                ); // convert meters/second to km/h
            case FTAverageSpeed:
                // var aSpeed =
                //     ($.getActivityValue(info, :averageSpeed, 0) as Float);
                // var aSpeedKMH = aSpeed * 3.6f; // convert meters/second to km/h
                // System.println([
                //     "getValueForField FTAverageSpeed aSpeed:",
                //     aSpeed,
                //     "aSpeedKMH:",
                //     aSpeedKMH,
                // ]);
                var avgSpeed =
                    ($.getActivityValue(info, :averageSpeed, 0) as Float) *
                    3.6f; // convert meters/second to km/h
                if (avgSpeed > 0) {
                    mCachedAverageSpeed = avgSpeed;
                }
                return mCachedAverageSpeed;
            case FTAverageCadence:
                var avgCadence =
                    $.getActivityValue(info, :averageCadence, 0) as Number;
                if (avgCadence > 0) {
                    mCachedAverageCadence = avgCadence;
                }
                return mCachedAverageCadence;
            case FTCadence:
                return $.getActivityValue(info, :currentCadence, 0) as Number;
            case FTNormalizedPower:
                return mNormalizedPower;
            case FTTotalAscent:
                return $.getActivityValue(info, :totalAscent, 0) as Number;
            case FTTotalDescent:
                return $.getActivityValue(info, :totalDescent, 0) as Number;
            case FTWork:
                return $.gPowerPerSec.getTotalJoules(); // Return total work in joules
            case FTMinutesElapsed:
                return (
                    ($.getActivityValue(info, :elapsedTime, 0) as Number) /
                    60000.0
                ); // convert milliseconds to minutes
            case FTIntensityFactor:
                return getIntensityFactor();
            case FTTrainingStressScore:
                return getTrainingStressScore(
                    $.getActivityValue(info, :timerTime, 0) as Number
                );
            default:
                return 0.0f;
        }
    }

    hidden function triggerNutritionAlert() {
        if (!(Attention has :playTone && System.getDeviceSettings().tonesOn)) {
            return;
        }

        Attention.playTone(Attention.TONE_LOUD_BEEP); // Soft initial warning
        System.println("Nutrition Alert Fired! Eat up.");
    }

    private var mLastAlertedCaloriesWindow as Number = -1;
    private var mAlertCaloriesActive as Boolean = false;
    private var mAlertCaloriesStartTime as Number = System.getTimer();

    private var mLastAlertedTimeWindow as Number = -1;
    private var mAlertTimeElapsedActive as Boolean = false;
    private var mAlertTimeElapsedStartTime as Number = System.getTimer();

    function isAlertCaloriesActive() as Boolean {
        if (mAlertCaloriesActive) {
            if (
                System.getTimer() - mAlertCaloriesStartTime <
                $.gAlertDisplayTimeMillisec
            ) {
                return true;
            }
            mAlertCaloriesActive = false;
        }
        return false;
    }

    function isAlertTimeElapsedActive() as Boolean {
        if (mAlertTimeElapsedActive) {
            if (
                System.getTimer() - mAlertTimeElapsedStartTime <
                $.gAlertDisplayTimeMillisec
            ) {
                return true;
            }
            mAlertTimeElapsedActive = false;
        }
        return false;
    }

    function hasActiveAlert(fieldType as FieldType) as Boolean {
        switch (fieldType) {
            case FTCalories:
                return isAlertCaloriesActive();
            case FTMinutesElapsed:
                return isAlertTimeElapsedActive();
            default:
                return false;
        }
    }
}
