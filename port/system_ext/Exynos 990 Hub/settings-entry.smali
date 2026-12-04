.method private static hyosAddHubHeader(Ljava/util/List;)V
    .locals 9

    const/4 v0, 0x0
    const/4 v1, 0x0
    const/4 v2, 0x0
    const-wide/32 v3, 0x68796f73

    :next_header
    invoke-interface {p0}, Ljava/util/List;->size()I
    move-result v5
    if-ge v0, v5, :add_header
    invoke-interface {p0, v0}, Ljava/util/List;->get(I)Ljava/lang/Object;
    move-result-object v5
    check-cast v5, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;
    iget-wide v6, v5, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;->id:J
    cmp-long v8, v6, v3
    if-eqz v8, :done
    sget v8, Lcom/android/settings/R$id;->my_device:I
    long-to-int v6, v6
    if-ne v6, v8, :advance
    add-int/lit8 v1, v0, 0x1
    iget v2, v5, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;->groupId:I

    :advance
    add-int/lit8 v0, v0, 0x1
    goto :next_header

    :add_header
    new-instance v0, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;
    invoke-direct {v0}, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;-><init>()V
    iput-wide v3, v0, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;->id:J
    iput v2, v0, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;->groupId:I
    const-string v2, "Exynos 990 Hub"
    iput-object v2, v0, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;->title:Ljava/lang/CharSequence;
    sget v2, Lcom/android/settings/R$drawable;->ic_settings_system_dashboard_filled:I
    iput v2, v0, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;->iconRes:I
    new-instance v2, Landroid/content/Intent;
    invoke-direct {v2}, Landroid/content/Intent;-><init>()V
    const-string v3, "io.hyos.exynoshub"
    const-string v4, "io.hyos.exynoshub.HubActivity"
    invoke-virtual {v2, v3, v4}, Landroid/content/Intent;->setClassName(Ljava/lang/String;Ljava/lang/String;)Landroid/content/Intent;
    iput-object v2, v0, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;->intent:Landroid/content/Intent;
    invoke-interface {p0, v1, v0}, Ljava/util/List;->add(ILjava/lang/Object;)V

    :done
    return-void
.end method
