// SPDX-License-Identifier: Apache-2.0
package nz.mega.sdk;

/** Pinned SDK v10.24.0 only. Both native constructors discard appKey; no
 * account, borrowed key, app registration, or logger. The SDK requires a
 * dedicated writable directory for its node index (even public-folder reads). */
public final class OcfDedicatedPublicFolderApi extends MegaApiJava {
    public static void disableSdkLogging() {
        MegaApi.setLogToConsole(false);
        MegaApi.setLogLevel(MegaApi.LOG_LEVEL_FATAL);
    }
    public OcfDedicatedPublicFolderApi(String privateIndexDirectory) {
        super(null, "OCF Private Audio Sources", privateIndexDirectory, null);
    }
    public synchronized void releaseAfterAsyncLogout() {
        if (megaApi != null) {
            MegaApi api = megaApi;
            megaApi = null;
            api.delete();
        }
    }
}
