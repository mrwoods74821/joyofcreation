hook.Add('InitPostEntity', 'zaurzo_drgbase_check', function()
    hook.Remove('InitPostEntity', 'zaurzo_drgbase_check')

    timer.Simple(1, function()
        if not DrGBase or not scripted_ents.GetStored('drgbase_nextbot') then
            local panel = vgui.Create('DFrame')

            panel:SetSize(500, 500)
            panel:Center()
            panel:MakePopup()
            panel:SetTitle('')

            local color = Color(25, 25, 25)
            local mat = Material('vgui/notice/drgbase.png')

            surface.CreateFont('zaurzo_drgbase_popup_1', {
                font = 'Arial',
                extended = false,
                size = 30,
                weight = 1000
            })

            surface.CreateFont('zaurzo_drgbase_popup_2', {
                font = 'Arial',
                extended = false,
                size = 15,
                weight = 1000
            })

            panel.Paint = function(self, w, h)
                draw.RoundedBox(10, 0, 0, w, h, color_white)
                draw.RoundedBox(10, 2, 2, w-4, h-4, color)

                draw.SimpleText('DrGBase Not Installed!', 'zaurzo_drgbase_popup_1', w / 2, 38, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText('This server has addons that require DrGBase, and will not function without it.', 'zaurzo_drgbase_popup_2', w / 2, 65, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText('Please install DrGBase if you want to use these addons!', 'zaurzo_drgbase_popup_2', w / 2, 85, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

                local size = 275

                surface.SetDrawColor(255, 255, 255)
                surface.SetMaterial(mat)
                surface.DrawTexturedRect(w / 2 - size / 2, h / 2 - size / 2, size, size)
            end

            local button = panel:Add('DButton')

            button:SetSize(200, 50)
            button:Center()
            button:SetPos(button:GetX(), button:GetY() + 175)

            local color_white = Color(255, 255, 255)

            button.Paint = function(self, w, h)
                surface.SetDrawColor(50, 50, 50)
                surface.DrawRect(0, 0, w, h)
                
                draw.SimpleText('Open DrGBase Page', 'zaurzo_drgbase_popup_2', w/2, h/2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            button.DoClick = function()
                gui.OpenURL('https://steamcommunity.com/workshop/filedetails/?id=1560118657')
            end

            timer.Create('zaurzo_install_drgbase', 30, 0, function()
                if scripted_ents.GetStored('drgbase_nextbot') then
                    return timer.Remove('zaurzo_install_drgbase')
                end

                chat.AddText(Color(255, 125, 125), 'This server does not have DrGBase installed! Please install it as this server contains addons that require it to function!')
            end)
        end
    end)
end)