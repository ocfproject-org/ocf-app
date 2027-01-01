// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview.sources;

import android.content.Context;
import android.os.Build;
import io.flutter.embedding.engine.FlutterEngine;
import java.io.File;
import java.io.RandomAccessFile;
import java.nio.channels.FileLock;
import java.nio.file.Files;
import java.util.UUID;
import org.ocfproject.ocf.preview.SourceBookmarksChannel;
import nz.mega.sdk.OcfDedicatedPublicFolderApi;

/** Explicit private-build-only adapter. No provider opened on startup. */
@androidx.annotation.Keep
public final class PrivateMegaSourceFactory {
    private static final long DECODE_RESERVE=512L*1024*1024;
    private static final String UUID_NAME="[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}";
    private static void requireDirectory(File f) throws Exception {
        if(Files.isSymbolicLink(f.toPath())||(!f.isDirectory()&&!f.mkdir())||!f.getCanonicalFile().equals(f.getAbsoluteFile()))throw new IllegalStateException("Private transfer storage unavailable");
    }
    /** Only delete recognizable, owned direct receipt files after taking the
     *  exclusive store lock. Unknown files and symlinks fail closed. */
    private static void recover(File root) throws Exception {
        File[] sessions=root.listFiles();if(sessions==null)throw new IllegalStateException("Private transfer storage unavailable");
        for(File session:sessions){
            if(session.getName().equals(".owner.lock"))continue;
            if(!session.getName().matches(UUID_NAME)||Files.isSymbolicLink(session.toPath())||!session.isDirectory())throw new IllegalStateException("Private transfer storage unavailable");
            File[] transfers=session.listFiles();if(transfers==null)throw new IllegalStateException("Private transfer storage unavailable");
            for(File folder:transfers){
                if(folder.getName().equals(MegaEphemeralIndex.DIRECTORY)){
                    MegaEphemeralIndex.remove(folder);
                    continue;
                }
                if(!folder.getName().matches(UUID_NAME)||Files.isSymbolicLink(folder.toPath())||!folder.isDirectory())throw new IllegalStateException("Private transfer storage unavailable");
                File[] files=folder.listFiles();if(files==null)throw new IllegalStateException("Private transfer storage unavailable");
                for(File f:files){
                    if(!(f.getName().equals("selected.part")||f.getName().equals("selected.audio"))||Files.isSymbolicLink(f.toPath())||!f.isFile()||!f.delete())throw new IllegalStateException("Private transfer storage unavailable");
                }
                if(!folder.delete())throw new IllegalStateException("Private transfer storage unavailable");
            }
            if(!session.delete())throw new IllegalStateException("Private transfer storage unavailable");
        }
    }
    public static AutoCloseable attach(FlutterEngine engine, Context context) throws Exception {
        if(Build.VERSION.SDK_INT<28)return new SourceChannel(engine,null);
        Context app=context.getApplicationContext();File root=new File(app.getNoBackupFilesDir().getCanonicalFile(),"audio-source-transfers-private");requireDirectory(root);
        File lockPath=new File(root,".owner.lock");if(Files.isSymbolicLink(lockPath.toPath()))throw new IllegalStateException("Private transfer storage unavailable");
        RandomAccessFile handle=new RandomAccessFile(lockPath,"rw");FileLock lock;
        try {lock=handle.getChannel().tryLock();if(lock==null)throw new IllegalStateException("Private transfer storage unavailable");}
        catch(Exception failure){handle.close();throw failure;}
        try {
            recover(root);OcfDedicatedPublicFolderApi.disableSdkLogging();
            MegaSourceBackend backend=new MegaSourceBackend(()->{
                File session=new File(root,UUID.randomUUID().toString());
                try{
                    requireDirectory(session);
                    File index=MegaEphemeralIndex.create(session);
                    OcfDedicatedPublicFolderApi api;
                    try {api=new OcfDedicatedPublicFolderApi(index.getAbsolutePath());}
                    catch(RuntimeException|LinkageError failure){MegaEphemeralIndex.remove(index);throw failure;}
                    return new MegaFolderBridge(api,session,()->{
                        // Native logout and destruction must finish before removing SQLite files.
                        try{api.releaseAfterAsyncLogout();}
                        finally{try{MegaEphemeralIndex.remove(index);}catch(Exception e){throw new SourceChannel.Failure("UNAVAILABLE");}}
                    });
                }
                catch(Exception e){throw new SourceChannel.Failure("UNAVAILABLE");}
            },DECODE_RESERVE);
            SourceChannel channel=new SourceChannel(engine,backend);SourceBookmarksChannel bookmarks=new SourceBookmarksChannel(engine,app);
            return ()->{channel.close();bookmarks.close();backend.closeAsync().whenCompleteAsync((unused,error)->{try{lock.release();}catch(Exception ignored){}try{handle.close();}catch(Exception ignored){}});};
        }catch(Exception e){lock.release();handle.close();throw e;}
    }
}
