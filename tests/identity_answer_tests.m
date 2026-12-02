#define MKS_UNIT_TEST 1
#import "../tweak/mks.m"

static int checks,failures,nativeCalls,searchCalls;
#define CHECK(value) do { checks++;if(!(value)) { failures++;fprintf(stderr,"FAIL line=%d %s\n",__LINE__,#value); } } while(0)
static CFTypeRef missingAnswer(CFStringRef key,uint32_t *type) {
    nativeCalls++;(void)key;if(type) *type=0;return NULL;
}
static CFTypeRef incompatibleAnswer(CFStringRef key,uint32_t *type) {
    nativeCalls++;(void)key;if(type) *type=6;return CFBridgingRetain(@123);
}
#if defined(MKS_ROOTHIDE)
static CFTypeRef primingAnswer(CFStringRef key,uint32_t *type) {
    nativeCalls++;CHECK(readingProfile>0);CHECK(currentProfile()==nil);CHECK(type==NULL);
    CHECK(key!=NULL);return CFBridgingRetain(@"native priming answer");
}
#endif
static CFTypeRef missingSearch(io_registry_entry_t entry,const char *plane,CFStringRef key,CFAllocatorRef allocator,IOOptionBits options) {
    (void)entry;(void)plane;(void)key;(void)allocator;(void)options;searchCalls++;return NULL;
}
static CFTypeRef presentSearch(io_registry_entry_t entry,const char *plane,CFStringRef key,CFAllocatorRef allocator,IOOptionBits options) {
    (void)entry;(void)plane;(void)allocator;(void)options;searchCalls++;
    if(CFEqual(key,CFSTR("IOPlatformUUID")))return CFBridgingRetain(@"12345678-1234-1234-1234-123456789ABC");
    const uint8_t bytes[]={0x10,0x20,0x30,0x40};return CFDataCreate(NULL,bytes,sizeof(bytes));
}
static CFTypeRef presentCreate(io_registry_entry_t entry,CFStringRef key,CFAllocatorRef allocator,IOOptionBits options) {
    return presentSearch(entry,NULL,key,allocator,options);
}
static CFStringRef nativeString(CFStringRef key) {
    (void)key;return CFBridgingRetain(@"native-string");
}
static CFDictionaryRef nativeVersion(void) {
    return CFBridgingRetain(@{@"ProductVersion":@"native-version",@"ProductBuildVersion":@"native-build",@"unrelated":@"keep"});
}
static int sysctlCalls;
static int nativeSysctlByName(const char *name,void *out,size_t *length,void *input,size_t inputLength) {
    (void)name;(void)out;(void)length;(void)input;(void)inputLength;sysctlCalls++;return 77;
}
static int nativeSysctl(int *name,u_int count,void *out,size_t *length,void *input,size_t inputLength) {
    (void)name;(void)count;return nativeSysctlByName(NULL,out,length,input,inputLength);
}
int main(int argc,char **argv) {
    @autoreleasepool {
        if(argc!=2)return 2;
        NSString *path=@(argv[1]);
        NSDictionary *profile=MKSGenerateProfile();
#if defined(MKS_ROOTHIDE)
        CHECK(useCommerceIdentityReads(@"storekitd"));
        for (NSString *name in @[@"AppStore",@"appstored",@"itunesstored",@"akd",@"accountsd",@"amsaccountsd",@"lockdownd",@"passd",@"Game",@"storekitd-helper",@"appstored-helper",@"appstore",@""])
            CHECK(!useCommerceIdentityReads(name));
        CHECK(!useCommerceIdentityReads(nil));
        NSDictionary *generated=profile[@"values"];
        CHECK([generated[@"ProductType"] isEqual:@"iPhone16,2"]);
        CHECK([generated[@"HWModelStr"] isEqual:@"D84AP"]);
        CHECK([generated[@"HardwarePlatform"] isEqual:@"T8130"]);
        CHECK([generated[@"ProductVersion"] isEqual:@"17.0"]);
        CHECK([generated[@"BuildVersion"] isEqual:@"21A329"]);
        CHECK([generated[@"ModelNumber"] isEqual:@"MU773LL/A"]);
        CHECK(![generated[@"SerialNumber"] isEqual:MKSGenerateProfile()[@"values"][@"SerialNumber"]]);
        CHECK([MKSMGValue(profile,@"ModelNumber") isEqual:[profile[@"values"][@"ModelNumber"] substringToIndex:5]]);
        CHECK([MKSMGValue(profile,@"MobileEquipmentIdentifier") isEqual:profile[@"values"][@"InternationalMobileEquipmentIdentity2"]]);
        CHECK(MKSMGValue(profile,@"InternationalMobileEquipmentIdentity2")==nil);
        CHECK(MKSMGValue(profile,@"HardwareModel")==nil);
        NSDictionary *legacy=MKSParseLegacy(MKSProfileHTMLParameters(profile),NULL);
        CHECK([MKSMGValue(legacy,@"RegionInfo") isEqual:@"LL/A"]);
        CHECK([MKSMGValue(legacy,@"RegionCode") isEqual:@"LL"]);
        NSMutableDictionary *explicitProfile=[profile mutableCopy],*explicitValues=[profile[@"values"] mutableCopy];
        explicitValues[@"MobileEquipmentIdentifier"]=@"A123456789ABCD";explicitProfile[@"values"]=explicitValues;
        CHECK([MKSMGValue(explicitProfile,@"MobileEquipmentIdentifier") isEqual:@"A123456789ABCD"]);
#else
        CHECK([MKSMGValue(profile,@"ModelNumber") isEqual:profile[@"values"][@"ModelNumber"]]);
        CHECK(MKSMGValue(profile,@"MobileEquipmentIdentifier")==nil);
#endif
        CHECK(MKSWriteProfile(profile,path,NULL));
        store=[[MKSProfileStore alloc] initWithPaths:@[path]];
        orig_MGGetStringAnswer=nativeString;
        for (int i=0;i<2;i++) {
            CFStringRef string=my_MGGetStringAnswer(CFSTR("ProductType"));
            CHECK([(__bridge id)string isEqual:MKSMGValue(profile,@"ProductType")]);
            if (string) CFRelease(string);
        }
        orig_CFCopySystemVersionDictionary=nativeVersion;
        CFDictionaryRef version=my_CFCopySystemVersionDictionary();
        CHECK([((__bridge NSDictionary *)version)[@"ProductVersion"] isEqual:MKSMGValue(profile,@"ProductVersion")]);
        CHECK([((__bridge NSDictionary *)version)[@"ProductBuildVersion"] isEqual:MKSMGValue(profile,@"BuildVersion")]);
        CHECK([((__bridge NSDictionary *)version)[@"unrelated"] isEqual:@"keep"]);
        CFRelease(version);
        orig_sysctlbyname=nativeSysctlByName;orig_sysctl=nativeSysctl;sysctlCalls=0;
        char buffer[128]={0};size_t length=sizeof(buffer);
        CHECK(my_sysctlbyname("hw.machine",buffer,&length,NULL,0)==0);
        CHECK([@(buffer) isEqual:MKSMGValue(profile,@"ProductType")] && sysctlCalls==0);
        length=sizeof(buffer);int mib[]={CTL_KERN,KERN_OSVERSION};
        CHECK(my_sysctl(mib,2,buffer,&length,NULL,0)==0);
        CHECK([@(buffer) isEqual:MKSMGValue(profile,@"BuildVersion")] && sysctlCalls==0);
        CHECK(my_sysctlbyname("hw.machine",NULL,NULL,buffer,1)==77 && sysctlCalls==1);
        CHECK(my_sysctlbyname("unrelated",NULL,NULL,NULL,0)==77 && sysctlCalls==2);
#if defined(MKS_ROOTHIDE)
        orig_MGCopyAnswerInternal=primingAnswer;nativeCalls=0;primeNativeIdentityCache();
        CHECK(nativeCalls==5 && readingProfile==0);
        CHECK([currentProfile() isEqual:profile]);
#endif
        orig_MGCopyAnswerInternal=missingAnswer;
        for(NSString *key in @[@"SerialNumber",@"MLBSerialNumber",@"UniqueChipID",@"UniqueDeviceIDData",
                              @"InternationalMobileEquipmentIdentity",@"WifiAddress",@"MobileEquipmentIdentifier",@"ModelNumber"]) {
            uint32_t types[]={0xffffffff,0xcafebabe};nativeCalls=0;
            CFTypeRef answer=my_MGCopyAnswerInternal((__bridge CFStringRef)key,&types[0]);
            CHECK(types[1]==0xcafebabe);
#if defined(MKS_ROOTHIDE)
            id expected=MKSMGValue(profile,key);
            CHECK(answer && [(__bridge id)answer isEqual:expected]);
            CHECK(types[0]==([expected isKindOfClass:NSNumber.class]?6:[expected isKindOfClass:NSData.class]?10:9));
            CHECK(nativeCalls==0);
            if(answer)CFRelease(answer);
            answer=my_MGCopyAnswerInternal((__bridge CFStringRef)key,NULL);
            CHECK(answer && [(__bridge id)answer isEqual:expected]);
            if(answer)CFRelease(answer);
#else
            CHECK(answer==NULL && types[0]==0 && nativeCalls==1);
#endif
        }
        uint32_t type=99;
        CHECK(my_MGCopyAnswerInternal(CFSTR("UnknownIdentityField"),&type)==NULL && type==0);
        orig_MGCopyAnswerInternal=incompatibleAnswer;
        nativeCalls=0;
        CFTypeRef answer=my_MGCopyAnswerInternal(CFSTR("SerialNumber"),&type);
#if defined(MKS_ROOTHIDE)
        CHECK([(__bridge id)answer isEqual:MKSMGValue(profile,@"SerialNumber")] && type==9 && nativeCalls==0);
#else
        CHECK([(__bridge id)answer isEqual:@123] && type==6);
#endif
        if(answer)CFRelease(answer);
        nativeCalls=0;
        answer=my_MGCopyAnswerInternal(CFSTR("ChipID"),&type);
#if defined(MKS_ROOTHIDE)
        CHECK(MKSMGValue(profile,@"ChipID")==nil);
        CHECK([(__bridge id)answer isEqual:@123] && type==6 && nativeCalls==1);
#else
        CHECK([(__bridge id)answer isEqual:MKSMGValue(profile,@"ChipID")] && type==6 && nativeCalls==1);
#endif
        if(answer)CFRelease(answer);
        orig_IORegistryEntrySearchCFProperty=missingSearch;
        NSArray *registryKeys=@[@"IOPlatformSerialNumber",@"unique-chip-id",@"die-id",@"IOMACAddress",@"mac-address-wifi0",@"mac-address-bluetooth0",@"local-mac-address",@"udid-version"];
        for(NSString *key in registryKeys) {
            searchCalls=0;
            answer=my_IORegistryEntrySearchCFProperty(0,"IOService",(__bridge CFStringRef)key,NULL,0);
#if defined(MKS_ROOTHIDE)
            CHECK(answer!=NULL && searchCalls==0);
            if([key isEqual:@"IOPlatformSerialNumber"]) CHECK([(__bridge id)answer isEqual:MKSMGValue(profile,@"SerialNumber")]);
            else if(answer) {
                CHECK(CFGetTypeID(answer)==CFDataGetTypeID());
                NSUInteger expected=[key isEqual:@"udid-version"]?4:([key isEqual:@"unique-chip-id"] || [key isEqual:@"die-id"])?8:6;
                CHECK([(__bridge NSData *)answer length]==expected);
                if([key isEqual:@"unique-chip-id"]) {
                    uint64_t actual=0;[(__bridge NSData *)answer getBytes:&actual length:8];
                    CHECK(CFSwapInt64LittleToHost(actual)==[MKSMGValue(profile,@"UniqueChipID") unsignedLongLongValue]);
                }
            }
#else
            CHECK(answer==NULL && searchCalls==1);
#endif
            if(answer)CFRelease(answer);
        }
        searchCalls=0;
        CHECK(my_IORegistryEntrySearchCFProperty(0,"IOService",CFSTR("UnrelatedProperty"),NULL,0)==NULL && searchCalls==1);
        CHECK(my_IORegistryEntrySearchCFProperty(0,"IOService",NULL,NULL,0)==NULL);
#if defined(MKS_ROOTHIDE)
        orig_IORegistryEntrySearchCFProperty=presentSearch;
        for(NSString *key in @[@"board-id",@"IOPlatformUUID",@"serial-number"]) {
            const uint8_t bytes[]={0x10,0x20,0x30,0x40};
            id native=[key isEqual:@"IOPlatformUUID"]?@"12345678-1234-1234-1234-123456789ABC":[NSData dataWithBytes:bytes length:sizeof(bytes)];searchCalls=0;
            answer=my_IORegistryEntrySearchCFProperty(0,"IOService",(__bridge CFStringRef)key,NULL,0);
            CHECK(answer && [(__bridge id)answer isEqual:native] && searchCalls==1);
            if(answer)CFRelease(answer);
        }
        orig_IORegistryEntrySearchCFProperty=missingSearch;
        commerceIdentityReads=YES;
        orig_IORegistryEntrySearchCFProperty=presentSearch;
        orig_IORegistryEntryCreateCFProperty=presentCreate;
        for (NSString *key in @[@"IOPlatformUUID",@"serial-number",@"board-id"]) {
            CFTypeRef native=presentSearch(0,NULL,(__bridge CFStringRef)key,NULL,0);
            id expected=[key isEqual:@"board-id"]?(__bridge id)native:MKSRegistryValue(profile,key,(__bridge id)native);
            CFTypeRef patched=my_IORegistryEntrySearchCFProperty(0,"IOService",(__bridge CFStringRef)key,NULL,0);
            CHECK([(__bridge id)patched isEqual:expected]);
            if (patched) CFRelease(patched);
            patched=my_IORegistryEntryCreateCFProperty(0,(__bridge CFStringRef)key,NULL,0);
            CHECK([(__bridge id)patched isEqual:expected]);
            if (patched) CFRelease(patched);
            if (native) CFRelease(native);
        }
        // Create must cover the existing Search identity whitelist, preserve
        // CFData/string/number shape, and never fabricate a missing property.
        for (NSString *key in registryKeys) {
            CFTypeRef native=presentCreate(0,(__bridge CFStringRef)key,NULL,0);
            id expected=MKSRegistryValue(profile,key,(__bridge id)native);
            CFTypeRef patched=my_IORegistryEntryCreateCFProperty(0,(__bridge CFStringRef)key,NULL,0);
            CHECK(patched && [(__bridge id)patched isEqual:expected]);
            CHECK(CFGetTypeID(patched)==CFGetTypeID(native));
            if(patched)CFRelease(patched);
            if(native)CFRelease(native);
        }
        CFTypeRef unknown=my_IORegistryEntryCreateCFProperty(0,CFSTR("UnrelatedProperty"),NULL,0);
        CFTypeRef nativeUnknown=presentCreate(0,CFSTR("UnrelatedProperty"),NULL,0);
        CHECK([(__bridge id)unknown isEqual:(__bridge id)nativeUnknown]);
        CFRelease(unknown);CFRelease(nativeUnknown);
        orig_IORegistryEntryCreateCFProperty=NULL;
        for (NSString *key in registryKeys)
            CHECK(my_IORegistryEntryCreateCFProperty(0,(__bridge CFStringRef)key,NULL,0)==NULL);
        CHECK(my_IORegistryEntryCreateCFProperty(0,NULL,NULL,0)==NULL);
        orig_IORegistryEntryCreateCFProperty=presentCreate;
        commerceIdentityReads=NO;
        // Non-commerce processes retain their original Create behavior.
        for (NSString *key in registryKeys) {
            CFTypeRef native=presentCreate(0,(__bridge CFStringRef)key,NULL,0);
            CFTypeRef patched=my_IORegistryEntryCreateCFProperty(0,(__bridge CFStringRef)key,NULL,0);
            CHECK([(__bridge id)patched isEqual:(__bridge id)native]);
            CFRelease(native);CFRelease(patched);
        }
        orig_IORegistryEntrySearchCFProperty=missingSearch;
#endif
        orig_MGCopyAnswerInternal=missingAnswer;
        CHECK(MKSWriteProfile(@{@"schemaVersion":@2,@"enabled":@NO,@"name":@"off",@"values":@{}},path,NULL));
        CFStringRef restoredString=my_MGGetStringAnswer(CFSTR("ProductType"));
        CHECK([(__bridge id)restoredString isEqual:@"native-string"]);CFRelease(restoredString);
        version=my_CFCopySystemVersionDictionary();
        CHECK([((__bridge NSDictionary *)version)[@"ProductVersion"] isEqual:@"native-version"]);CFRelease(version);
        CHECK(my_sysctlbyname("hw.machine",buffer,&length,NULL,0)==77 && sysctlCalls==3);
        CHECK(my_sysctl(mib,2,buffer,&length,NULL,0)==77 && sysctlCalls==4);
#if defined(MKS_ROOTHIDE)
        commerceIdentityReads=YES;
        orig_IORegistryEntrySearchCFProperty=presentSearch;
        for (NSString *key in [registryKeys arrayByAddingObjectsFromArray:@[@"IOPlatformUUID",@"serial-number"]]) {
            CFTypeRef native=presentCreate(0,(__bridge CFStringRef)key,NULL,0);
            CFTypeRef restored=my_IORegistryEntryCreateCFProperty(0,(__bridge CFStringRef)key,NULL,0);
            CHECK([(__bridge id)restored isEqual:(__bridge id)native]);
            if (restored) CFRelease(restored);
            restored=my_IORegistryEntrySearchCFProperty(0,"IOService",(__bridge CFStringRef)key,NULL,0);
            CHECK([(__bridge id)restored isEqual:(__bridge id)native]);
            if (restored) CFRelease(restored);
            if (native) CFRelease(native);
        }
        commerceIdentityReads=NO;
        orig_IORegistryEntrySearchCFProperty=missingSearch;
#endif
        type=99;
        CHECK(my_MGCopyAnswerInternal(CFSTR("SerialNumber"),&type)==NULL && type==0);
        searchCalls=0;
        CHECK(my_IORegistryEntrySearchCFProperty(0,"IOService",CFSTR("IOPlatformSerialNumber"),NULL,0)==NULL && searchCalls==1);
        [NSFileManager.defaultManager removeItemAtPath:path error:NULL];
#if defined(MKS_ROOTHIDE)
        const char *scheme="roothide";
#else
        const char *scheme="rootless";
#endif
        printf("IDENTITY_ANSWER %s checks=%d failures=%d; native-call ordering, MG types, registry search whitelist and disable verified\n",scheme,checks,failures);
        return failures?1:0;
    }
}
