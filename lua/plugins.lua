local function setup_telescope ()
    require ("telescope").setup ({
        defaults = {
            mappings = {
                i = {
                    ["<M-n>"] = require ("telescope.actions").insert_original_cword,
                    ["<M-N>"] = require ("telescope.actions").insert_original_cWORD,
                },
            },

            path_display = {
                "filename_first",
            },
        },

        pickers = {
            find_files = {
                hidden = true,
            },
        },
    })
end

local function setup_treesitter ()
    local make_moves = function (direction, loc)
        local moves = {
            f = "@function.outer",
            p = "@parameter.inner",
            c = "@class.outer",
        }

        local r = {}

        local bind = (function ()
            if direction == "next" then
                return "-"
            else
                assert (direction == "previous")
                return "\\"
            end
        end) ()
        for key, val in pairs (moves) do
            key = bind .. key
            if loc == "end" then
                key = string.upper (key)
            else
                assert (loc == "start")
            end
            r[key] = val
        end

        return r
    end
    require ("nvim-treesitter.configs").setup ({
        -- A list of parser names, or "all"
        ensure_installed = {
            "c",
            "lua",
            "cpp",
            "groovy",
            "java",
            "kotlin",
            "python",
        },

        -- Install parsers synchronously (only applied to `ensure_installed`)
        sync_install = false,

        -- Automatically install missing parsers when entering buffer
        -- Recommendation: set to false if you don"t have `tree-sitter` CLI installed locally
        auto_install = false,

        indent = {
            enable = true,
            disable = { "cpp", "c" },
        },

        highlight = {
            -- `false` will disable the whole extension
            enable = true,
            disable = function (lang, buf)
                if lang == "html" then
                    print ("disabled")
                    return true
                end

                local max_filesize = 100 * 1024 -- 100 KB
                local ok, stats = pcall (vim.loop.fs_stat, vim.api.nvim_buf_get_name (buf))
                if ok and stats and stats.size > max_filesize then
                    vim.notify (
                        "File larger than 100KB treesitter disabled for performance",
                        vim.log.levels.WARN,
                        { title = "Treesitter" }
                    )
                    return true
                end
            end,
        },

        textobjects = {
            select = {
                enable = true,

                -- Automatically jump forward to textobj, similar to targets.vim
                lookahead = true,

                keymaps = {
                    -- You can use the capture groups defined in textobjects.scm
                    ["af"] = "@function.outer",
                    ["if"] = "@function.inner",
                    ["ac"] = "@class.outer",
                    -- You can optionally set descriptions to the mappings (used in the desc parameter of
                    -- nvim_buf_set_keymap) which plugins like which-key display
                    ["ic"] = { query = "@class.inner", desc = "Select inner part of a class region" },
                    -- You can also use captures from other query groups like `locals.scm`
                    ["as"] = { query = "@local.scope", query_group = "locals", desc = "Select language scope" },

                    ["ay"] = "@parameter.outer",
                    ["iy"] = "@parameter.inner",
                },
                -- You can choose the select mode (default is charwise 'v')
                --
                -- Can also be a function which gets passed a table with the keys
                -- * query_string: eg '@function.inner'
                -- * method: eg 'v' or 'o'
                -- and should return the mode ('v', 'V', or '<c-v>') or a table
                -- mapping query_strings to modes.
                selection_modes = {
                    ["@parameter.outer"] = "v", -- charwise
                    ["@function.outer"] = "V", -- linewise
                    ["@class.outer"] = "<c-v>", -- blockwise
                },
                -- If you set this to `true` (default is `false`) then any textobject is
                -- extended to include preceding or succeeding whitespace. Succeeding
                -- whitespace has priority in order to act similarly to eg the built-in
                -- `ap`.
                --
                -- Can also be a function which gets passed a table with the keys
                -- * query_string: eg '@function.inner'
                -- * selection_mode: eg 'v'
                -- and should return true or false
                include_surrounding_whitespace = true,
            },

            move = {
                enable = true,
                set_jumps = true, -- whether to set jumps in the jumplist
                goto_next_start = make_moves ("next", "start"),
                goto_next_end = make_moves ("next", "end"),
                goto_previous_start = make_moves ("previous", "start"),
                goto_previous_end = make_moves ("previous", "end"),
                -- Below will go to either the start or the end, whichever is closer.
                -- Use if you want more granular movements
                -- Make it even more gradual by adding multiple queries and regex.
                -- goto_next = {
                --     ["]d"] = "@conditional.outer",
                -- },
                -- goto_previous = {
                --     ["[d"] = "@conditional.outer",
                -- },
            },

            lsp_interop = {
                enable = true,
                border = "none",
                floating_preview_opts = {},
                peek_definition_code = {
                    ["<leader>df"] = "@function.outer",
                    ["<leader>dF"] = "@class.outer",
                },
            },
        },
    })
end

local function setup_lsp ()
    local lsp_utils = require ("lspconfig/util")

    local servers = {
        "clangd",
        "rust_analyzer",
        -- 'pyright',
    }

    vim.lsp.config ("*", {
        -- capabilities = require ("cmp_nvim_lsp").default_capabilities (),
        -- capabilities = require('blink.cmp').get_lsp_capabilities(config.capabilities)
    })

    vim.lsp.config ("clangd", {
        cmd = { "clangd" },
        root_dir = function (bufnr, on_dir)
            local fname = vim.api.nvim_buf_get_name (bufnr)
            local root = lsp_utils.root_pattern (".clangd", "compile_commands.json", "compile_flags.txt") (fname)
            if root then
                on_dir (root)
            end
        end,
    })

    for _, lsp in ipairs (servers) do
        vim.lsp.enable (lsp)
    end

    vim.api.nvim_create_autocmd ("LspAttach", {
        callback = function (e)
            local opts = { buffer = e.buf }

            vim.bo[e.buf].formatexpr = nil
            vim.bo[e.buf].omnifunc = nil

            local client = vim.lsp.get_client_by_id (e.data.client_id)
            if client.server_capabilities.signatureHelpProvider then
                -- require ('lsp-overloads').setup (client, { })
            end

            vim.keymap.set ("n", "gd", "<cmd>Telescope lsp_definitions<cr>", opts)
            vim.keymap.set ("n", "gD", function ()
                vim.lsp.buf.declaration ()
            end, opts)
            vim.keymap.set ("n", "K", function ()
                vim.lsp.buf.hover ()
            end, opts)
            vim.keymap.set ("n", "<leader>lc", function ()
                vim.lsp.buf.code_action ()
            end, opts)
            vim.keymap.set ("n", "<leader>lrr", "<cmd>Telescope lsp_references<cr>", opts)
            vim.keymap.set ("n", "<leader>ls", "<cmd>LspClangdSwitchSourceHeader<cr>", opts)
            vim.keymap.set ("n", "<leader>li", "<cmd>Telescope lsp_implementations<cr>", opts)
            vim.keymap.set ("n", "<leader>lrn", function ()
                vim.lsp.buf.rename ()
            end, opts)
            -- vim.keymap.set ("n", "<leader>=", function () vim.lsp.buf.format () end, opts)
            vim.keymap.set ("i", "<C-h>", function ()
                vim.lsp.buf.signature_help ()
            end, opts)
            vim.keymap.set ("n", "]d", function ()
                vim.diagnostic.goto_next ()
            end, opts)
            vim.keymap.set ("n", "[d", function ()
                vim.diagnostic.goto_prev ()
            end, opts)
            -- vim.keymap.set ("n", '<space>e', function () vim.lsp.diagnostic.show_line_diagnostics () end, opts)
        end,
    })
end

local function setup_gitsigns ()
    require ("gitsigns").setup ({
        sign_priority = 1,
        current_line_blame_formatter = "<author>, <author_time:%R> - <summary> (<abbrev_sha>)",

        signs = {
            add = { text = "+" },
            delete = { text = "-" },
            change = { text = "~" },
            topdelete = { text = "-" },
            -- untracked = { text = "^" },
        },

        signs_staged = {
            add = { text = "+" },
            delete = { text = "-" },
            change = { text = "~" },
            topdelete = { text = "-" },
            -- untracked = { text = "^" },
        },

        on_attach = function (bufnr)
            local gitsigns = require ("gitsigns")

            local function map (mode, l, r, opts)
                opts = opts or {}
                opts.buffer = bufnr
                vim.keymap.set (mode, l, r, opts)
            end

            -- Navigation
            map ("n", "]c", function ()
                if vim.wo.diff then
                    vim.cmd.normal ({ "]c", bang = true })
                else
                    gitsigns.nav_hunk ("next")
                end
            end)

            map ("n", "[c", function ()
                if vim.wo.diff then
                    vim.cmd.normal ({ "[c", bang = true })
                else
                    gitsigns.nav_hunk ("prev")
                end
            end)

            -- Actions
            map ("n", "<leader>hs", gitsigns.stage_hunk)
            map ("n", "<leader>hu", gitsigns.undo_stage_hunk)
            map ("n", "<leader>hr", gitsigns.reset_hunk)

            map ("v", "<leader>hs", function ()
                gitsigns.stage_hunk ({ vim.fn.line ("."), vim.fn.line ("v") })
            end)

            map ("v", "<leader>hr", function ()
                gitsigns.reset_hunk ({ vim.fn.line ("."), vim.fn.line ("v") })
            end)

            map ("n", "<leader>hS", gitsigns.stage_buffer)
            map ("n", "<leader>hR", gitsigns.reset_buffer)
            map ("n", "<leader>hp", gitsigns.preview_hunk)
            map ("n", "<leader>hi", gitsigns.preview_hunk_inline)
            map ("n", "<leader>hb", function ()
                gitsigns.blame_line ({ full = true })
            end)
            map ("n", "<leader>hd", gitsigns.diffthis)
            map ("n", "<leader>hD", function ()
                gitsigns.diffthis ("~")
            end)
            map ("n", "<leader>hQ", function ()
                gitsigns.setqflist ("all")
            end)
            map ("n", "<leader>hq", gitsigns.setqflist)
            -- Toggles
            map ("n", "<leader>tb", gitsigns.toggle_current_line_blame)
            -- map ('n', '<leader>tw', gitsigns.toggle_word_diff)
            -- Text object
            map ({ "o", "x" }, "ih", gitsigns.select_hunk)
        end,
    })
end

local function setup_oil ()
    require ("oil").setup ({
        default_file_explorer = true,
        columns = { "size" },
        delete_to_trash = true,
        view_options = {
            show_hidden = true,
        },
    })
end

local function setup_flit ()
    require ("flit").setup ({})
end

local function setup_leap ()
    require ("leap").set_default_mappings ()
end

local function setup_conform ()
    require ("conform").setup ({
        formatters_by_ft = {
            c = { "clang-format" },
            cpp = { "clang-format" },
            objc = { "clang-format" },
            objcpp = { "clang-format" },
            lua = { "stylua" },
            cmake = { "cmake_format" },
            python = { "ruff_format" },
            rust = { "rustfmt" },
            json = { "prettier" },
        },
    })
end

local function setup_blink_cmp ()
    local cmp = require ("blink/cmp")
    require ("blink/cmp").setup ({
        completion = {
            accept = { auto_brackets = { enabled = false } },
            -- list = { selection = { preselect = false, auto_insert = true } },
            list = { selection = { preselect = true, auto_insert = false } },
            menu = {
                auto_show = false,
            },
            ghost_text = { enabled = true },
            -- documentation = {
            --     auto_show = true,
            --     auto_show_delay_ms = 500,
            -- },
        },
        signature = {
            enabled = true,
            trigger = {
                show_on_trigger_character = false,
                show_on_insert = false,
                show_on_insert_on_trigger_character = false,
            },
        },
        keymap = {
            preset = "default",
            ["<C-u>"] = { "scroll_signature_up", "fallback" },
            ["<C-d>"] = { "scroll_signature_down", "fallback" },
            ["<Tab>"] = { "select_and_accept", "fallback" },
            ["<C-space>"] = { "show", "show_documentation", "hide_documentation" },
            ["<A-j>"] = { "show", "show_documentation", "hide_documentation" },
        },
    })
end
----------------------------------------------------------------------

local function setup_plugins ()
    setup_telescope ()
    -- setup_treesitter ()
    -- setup_lsp ()
    setup_gitsigns ()
    setup_oil ()
    setup_flit ()
    setup_leap ()
    setup_conform ()
    -- setup_blink_cmp ()
end

setup_plugins ()
