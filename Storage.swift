import Foundation
// Only files from a new, private driver directory can be removed here.
final class Staging {
 let directory=FileManager.default.temporaryDirectory.appendingPathComponent("PixScan-"+UUID().uuidString,isDirectory:true)
 func create()throws{
 try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
 }
 func read(_ url:URL)throws->Data{
 guard url.deletingLastPathComponent().resolvingSymlinksInPath().path==directory.resolvingSymlinksInPath().path,
 try url.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink != true else{throw CocoaError(.fileReadNoPermission)}
 return try Data(contentsOf:url,options:.uncached)
 }
 func clear(){try? FileManager.default.removeItem(at:directory)}
 deinit{clear()}
}
