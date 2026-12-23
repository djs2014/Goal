import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class NormPowerEngine {
    // Normalized power (30-second ring buffer)
    hidden const WINDOW_SIZE = 30;
    hidden var mPowerDataPer30Sec as Array<Number> = new Array<Number>[WINDOW_SIZE];
    hidden var mBufferIndex as Number = 0;
    hidden var mBufferCount as Number = 0;
    hidden var mBufferSum as Number = 0;
    hidden var mGlobalNP as Number = 0;

    // Low-memory running registers for global NP
    hidden var mSumPowerToFourth as Double = 0.0d;
    hidden var mTotalNPSamples as Long = 0l;

    function initialize() {
        for (var i = 0; i < WINDOW_SIZE; i++) {
            mPowerDataPer30Sec[i] = 0;
        }
    }

    // Call 1 time per second while activity timer is running
    function compute(power as Number) as Number {
        var power30 = calculatePower30(power);
        mGlobalNP = calculateNormalizedPower(power30);
        //$.logInfo("Power: " + power + " 30s Avg: " + power30 + " NP: " + mGlobalNP);
        return mGlobalNP;
    }

    hidden function calculatePower30(power as Number) as Number {
        if (mBufferCount == WINDOW_SIZE) {
            mBufferSum -= mPowerDataPer30Sec[mBufferIndex];
        } else {
            mBufferCount++;
        }
        mPowerDataPer30Sec[mBufferIndex] = power;
        mBufferSum += power;
        mBufferIndex = (mBufferIndex + 1) % WINDOW_SIZE;

        return (mBufferSum / mBufferCount).toNumber();
    }

    hidden function calculateNormalizedPower(PowerPer30 as Number) as Number {
        // Only start accumulating data once our initial 30-second buffer fills up
        if (mBufferCount < WINDOW_SIZE) {
            return 0;
        }

        // Add the current 30s rolling average (raised to the 4th power) to our lifetime total
        mSumPowerToFourth += Math.pow(PowerPer30, 4);
        mTotalNPSamples++; // Track total seconds spent calculating NP

        // Calculate the mean over the ENTIRE ride duration
        var globalAvg = mSumPowerToFourth / mTotalNPSamples;

        // Return the 4th root
        return Math.pow(globalAvg, 0.25).toNumber();
    }
}
