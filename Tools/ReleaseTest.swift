import Foundation
@main struct ReleaseTest{
 static func main() throws{
 let resources=URL(fileURLWithPath:"PixScan.app/Contents/Resources",isDirectory:true)
 let test=URL(fileURLWithPath:"/Library/Image Capture/Devices",isDirectory:true)
 precondition(!DriverCheck.installed(in:[resources]))
 print("Local driver detected:",DriverCheck.installed(in:[test]))
 var tables=[[String:String]]()
 for language in ["ru","en"]{
 let folder=resources.appendingPathComponent(language+".lproj")
 let data=try Data(contentsOf:folder.appendingPathComponent("Localizable.strings"))
 let table=try PropertyListSerialization.propertyList(from:data,format:nil) as! [String:String]
 let bundle=Bundle(url:folder)!
 for (key,value) in table{
 precondition(bundle.localizedString(forKey:key,value:"missing",table:nil)==value)
 precondition(key.components(separatedBy:"%@").count==value.components(separatedBy:"%@").count)
 precondition(!value.isEmpty)
 if language=="en"{precondition(value.range(of:"[А-Яа-яЁё]",options:.regularExpression)==nil)}
 }
 print(language,table.count,table["Сканирование"]!)
 tables.append(table)
 }
 precondition(Set(tables[0].keys)==Set(tables[1].keys))
 print("PASS")
 }
}
