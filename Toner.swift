import Foundation
enum Toner {
 static let tool="/Library/Printers/HUAWEI/Utility/TonerSupplyToolHW.app/Contents/MacOS/TonerSupplyToolHW"
 static func run(_ path:String,_ args:[String])->String {
 let task=Process(),pipe=Pipe()
 task.executableURL=URL(fileURLWithPath:path);task.arguments=args
 task.environment=["LANG":"C","LC_ALL":"C","PATH":"/usr/bin:/bin:/usr/sbin:/sbin"]
 task.standardOutput=pipe;task.standardError=FileHandle.nullDevice
 do{try task.run()}catch{return ""}
 DispatchQueue.global().asyncAfter(deadline:.now()+9){if task.isRunning{task.terminate()}}
 return String(decoding:pipe.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
 }
 static func queues()->[(String,String)]{
 run("/usr/bin/lpstat",["-v"]).components(separatedBy:"\n").compactMap{line in
 guard line.lowercased().contains("pixlab"),let div=line.range(of:": "),let name=line[..<div.lowerBound].split(separator:" ").last else{return nil}
 return(String(name),String(line[div.upperBound...]))
 }
 }
}
import ApplicationServices
import SwiftUI
struct Reading:Equatable{
 let label:String
 let source:String
 var percent:Int?=nil
}
extension Toner {
 static func metrics(_ attrs:[String:Any],source:String)->Reading?{
 let levels=attrs["marker-levels"] as? [Int] ?? []
 let types=attrs["marker-types"] as? [String] ?? []
 let reasons=attrs["printer-state-reasons"] as? [String] ?? []
 if reasons.contains(where:{$0.hasPrefix("toner-empty")}){return Reading(label:tr("Пусто"),source:source)}
 if reasons.contains(where:{$0.hasPrefix("toner-low")}){return Reading(label:tr("Низкий"),source:source)}
 for (i,n) in levels.enumerated() where (0...100).contains(n){
 let kind=i<types.count ? types[i].lowercased():""
 if ["toner","toner-cartridge","ink-cartridge","ink"].contains(kind) || (kind.isEmpty && levels.count==1){
 return Reading(label:"\(n) %",source:source,percent:n)
 }
 }
 return nil
 }
 static func ipp(_ report:String)->Reading?{
 var attrs=[String:Any]()
 for line in report.components(separatedBy:"\n"){
 guard let split=line.range(of:" = ") else{continue}
 let key=line[..<split.lowerBound].split(separator:" ").first.map(String.init) ?? ""
 let values=line[split.upperBound...].split(separator:",").map{$0.trimmingCharacters(in:.whitespaces)}
 if key=="marker-levels"{attrs[key]=values.map{Int($0) ?? -1}}
 else if key=="marker-types" || key=="printer-state-reasons"{attrs[key]=values}
 else if key=="printer-supply"{
 for supply in values where supply.lowercased().contains("type=toner") && !supply.lowercased().contains("waste"){
 var pairs=[String:String]()
 for part in supply.split(separator:";"){let a=part.split(separator:"=",maxSplits:1);if a.count==2{pairs[String(a[0])]=String(a[1])}}
 if let l=Double(pairs["level"] ?? ""),let max=Double(pairs["maxcapacity"] ?? ""),max>0,l>=0,l<=max{
 let value=Int((100*(l/max)).rounded())
 return Reading(label:"\(value) %",source:"IPP",percent:value)
 }
 }
 }
 }
 return metrics(attrs,source:"IPP")
 }
 static func read(_ name:String,_ uri:String)->Reading?{
 var cached:Reading?
 if let printer=PMPrinterCreateFromPrinterID(name as CFString){ defer{PMRelease(UnsafeMutableRawPointer(printer))}
 var dict:Unmanaged<CFDictionary>?
 if PMPrinterCopyState(printer,&dict)==0,let attrs=dict?.takeRetainedValue() as? [String:Any]{
 cached=metrics(attrs,source:tr("Очередь macOS"))
 }
 }
 var endpoint=uri
 if uri.hasPrefix("dnssd://") || uri.hasPrefix("mdns://"){
 let raw=String(uri.dropFirst(uri.hasPrefix("dnssd") ? 8:7)).components(separatedBy:"._").first ?? ""
 let service=raw.removingPercentEncoding ?? raw
 if service.lowercased().contains("pixlab"),!service.contains("/"),!service.contains(":"){
 let type=uri.contains("._ipps.") ? "_ipps":"_ipp"
 endpoint=run("/usr/bin/ippfind",["-T","3",service+"."+type+"._tcp.local.","--print"]).components(separatedBy:"\n").first ?? ""
 }
 }
 if let u=URL(string:endpoint),["ipp","ipps"].contains(u.scheme ?? ""),u.host != nil,u.user==nil{
 if let r=ipp(run("/usr/bin/ipptool",["-T","5","-tv",endpoint,"/usr/share/cups/ipptool/get-printer-attributes.test"])){return r}
 }
 return cached
 }
}
class Supply:ObservableObject{
 @Published var names=[String]()
 @Published var current=""
 @Published var result:Reading?
 @Published var checking=false
 @Published var checked:Date?
 func refresh(_ choice:String=""){
 guard !checking else{return}
 checking=true
 let preferred=choice.isEmpty ? UserDefaults.standard.string(forKey:"queue") ?? "":choice
 DispatchQueue.global(qos:.utility).async{
 let choices=Toner.queues()
 let pair=choices.first{$0.0==preferred} ?? choices.first{ $0.1.hasPrefix("dnssd://") || $0.1.hasPrefix("ipp://") || $0.1.hasPrefix("ipps://") } ?? choices.first
 let reading=pair.flatMap{Toner.read($0.0,$0.1)}
 DispatchQueue.main.async{
 self.names=choices.map{$0.0};self.current=pair?.0 ?? ""
 if let pair{UserDefaults.standard.set(pair.0,forKey:"queue")}
 self.result=reading;self.checking=false;self.checked=Date()
 }
 }
 }
}
