// SPDX-License-Identifier: Apache-2.0
package nz.mega.sdk;

/** Pinned SDK v10.24.0 only. Both native constructors discard appKey; no
 * account, borrowed key, app registration, or logger. The SDK requires a
 * dedicated writable directory for its node index (even public-folder reads). */
public final class OcfDedicatedPublicFolderApi extends MegaApiJava {
    public static void disableSdkLogging() {
        MegaApi.setLogToConsole(false);
        MegaApi.setLogLevel(MegaApi.LOG_LEVEL_FATAL);
        MegaApi.setLogJSON(MegaApi.JSON_LOG_NONE);
        if (MegaApi.getLogJSON() != MegaApi.JSON_LOG_NONE) {
            throw new IllegalStateException("Unable to disable SDK JSON logging");
        }
    }
    public OcfDedicatedPublicFolderApi(String privateIndexDirectory) {
        super(null, "OCF Private Audio Sources", privateIndexDirectory, null);
        megaApi.setLogExtraForModules(false, false);
    }
    public synchronized void releaseAfterAsyncLogout() {
        if (megaApi != null) {
            MegaApi api = megaApi;
            megaApi = null;
            api.delete();
        }
    }
}
