#import <Foundation/Foundation.h>
#import "MKSProfile.h"
#include <sys/stat.h>
static int checks, failures;
#define CHECK(c) do { checks++; if (!(c)) { failures++; fprintf(stderr,"FAIL line=%d %s\n",__LINE__,#c); } } while(0)
int main(int argc,char **argv) {
    @autoreleasepool {
        if (argc!=3) return 2;
#ifndef MKS_CUSTOM_REGION_API
        printf("CUSTOM_REGION unsupported: region selection and persistence absent\n");
        return 3;
#else
        NSMutableArray *cases=[NSMutableArray new];
        NSString *path=[@(argv[1]) stringByAppendingPathComponent:@"generation-options.json"];
        NSDictionary *regions=@{@"US":@"LL",@"CA":@"CL",@"DE":@"DN",@"CN":@"CH",@"HK":@"ZP"};
        for (NSString *region in regions) for (NSNumber *major in @[@16,@17,@18]) {
            CHECK(MKSSaveGenerationOptions(major.integerValue,region,path,NULL));
            NSData *saved=[NSData dataWithContentsOfFile:path];
            NSDictionary *options=[NSJSONSerialization JSONObjectWithData:saved options:0 error:NULL];
            CHECK(([options isEqual:@{@"schemaVersion":@2,@"iosMajor":major,@"region":region}]));
            struct stat st;CHECK(stat(path.fileSystemRepresentation,&st)==0 && (st.st_mode&0777)==0644);
            NSMutableSet *serials=[NSMutableSet new];
            for (int i=0;i<20;i++) {
                NSDictionary *profile=MKSGenerateProfileUsingSettings(path,NULL),*v=profile[@"values"];
                NSString *suffix=[regions[region] stringByAppendingString:@"/A"];
                CHECK(profile && MKSProfileHTMLRuleErrors(profile).count==0);
                CHECK([v[@"RegionCode"] isEqual:regions[region]]);
                CHECK([v[@"RegionInfo"] isEqual:suffix]);
                CHECK([v[@"ModelNumber"] hasSuffix:suffix]);
                CHECK([v[@"ProductVersion"] hasPrefix:[major.stringValue stringByAppendingString:@"."]]);
                CHECK([v[@"BuildVersion"] isEqual:MKSBuildForVersion(v[@"ProductType"],v[@"ProductVersion"])]);
                CHECK([MKSParseProfile(MKSEncodeProfile(profile,NULL),NULL) isEqual:profile]);
                NSString *line=MKSProfileHTMLParameters(profile);
                [cases addObject:@{@"line":line,@"product":v[@"ProductType"],@"region":region,@"expected":@YES}];
                [cases addObject:@{@"line":line,@"product":v[@"ProductType"],@"region":[region isEqual:@"US"]?@"CN":@"US",@"expected":@NO}];
                NSMutableArray *badFields=[[line componentsSeparatedByString:@"----"] mutableCopy];badFields[11]=@"T9999";
                [cases addObject:@{@"line":[badFields componentsJoinedByString:@"----"],@"product":v[@"ProductType"],@"region":region,@"expected":@NO}];
                NSDictionary *legacy=MKSParseLegacy(line,NULL);
                CHECK(legacy && MKSProfileHTMLRuleErrors(legacy).count==0);
                CHECK([MKSProfileHTMLParameters(legacy) isEqual:line]);
#ifdef MKS_ROOTHIDE
                CHECK([MKSMGValue(legacy,@"RegionCode") isEqual:regions[region]]);
#endif
                CHECK([MKSMGValue(profile,@"RegionCode") isEqual:regions[region]]);
                CHECK([MKSMGValue(profile,@"RegionInfo") isEqual:suffix]);
                [serials addObject:v[@"SerialNumber"]];
                for (NSDictionary *change in @[@{@"RegionCode":@"XX"},@{@"RegionInfo":@"BAD/A"},@{@"ModelNumber":@"MU773XX/A"}]) {
                    NSMutableDictionary *bad=[profile mutableCopy],*values=[v mutableCopy];
                    [values addEntriesFromDictionary:change];bad[@"values"]=values;
                    CHECK(MKSProfileHTMLRuleErrors(bad).count>0);
                }
            }
            CHECK(serials.count==20);
            CHECK([saved isEqual:[NSData dataWithContentsOfFile:path]]);
            CHECK(!MKSSaveGenerationOptions(major.integerValue,@"XX",path,NULL));
            CHECK(!MKSSaveGenerationOptions(19,region,path,NULL));
            CHECK([saved isEqual:[NSData dataWithContentsOfFile:path]]);
            CHECK([MKSGenerateProfileForOptions(major.integerValue,regions[region],NULL)[@"values"][@"RegionCode"] isEqual:regions[region]]);
        }
        for (id bad in @[@"XX",@"",@"us",@123,NSNull.null]) {
            NSDictionary *options=@{@"schemaVersion":@2,@"iosMajor":@17,@"region":bad};
            [[NSJSONSerialization dataWithJSONObject:options options:0 error:NULL] writeToFile:path atomically:YES];
            CHECK(!MKSGenerateProfileUsingSettings(path,NULL));
        }
        for (NSDictionary *bad in @[@{@"schemaVersion":@2,@"iosMajor":@17},
            @{@"schemaVersion":@1,@"iosMajor":@17,@"region":@"CN"},
            @{@"schemaVersion":@2,@"iosMajor":@17,@"region":@"CN",@"extra":@1},
            @{@"schemaVersion":@2,@"iosMajor":@YES,@"region":@"CN"}]) {
            [[NSJSONSerialization dataWithJSONObject:bad options:0 error:NULL] writeToFile:path atomically:YES];
            CHECK(!MKSGenerateProfileUsingSettings(path,NULL));
        }
        CHECK(MKSSaveIOSMajor(16,path,NULL));
        CHECK([MKSGenerateProfileUsingSettings(path,NULL)[@"values"][@"RegionCode"] isEqual:@"LL"]);
        CHECK([NSFileManager.defaultManager removeItemAtPath:path error:NULL]);
        CHECK([MKSGenerateProfileUsingSettings(path,NULL)[@"values"][@"RegionCode"] isEqual:@"LL"]);
        CHECK([[NSJSONSerialization dataWithJSONObject:cases options:0 error:NULL] writeToFile:@(argv[2]) atomically:YES]);
        printf("CUSTOM_REGION checks=%d failures=%d regions=5 ios_majors=3 samples=300\n",checks,failures);
        return failures?1:0;
#endif
    }
}
