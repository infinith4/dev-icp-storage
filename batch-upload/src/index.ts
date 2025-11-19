#!/usr/bin/env node

import { Command } from 'commander'
import { uploadVideo } from './upload'
import { compressVideo } from './compress'
import dotenv from 'dotenv'
import chalk from 'chalk'
import path from 'path'
import fs from 'fs'

dotenv.config()

const program = new Command()

program
  .name('icp-batch-upload')
  .description('Batch upload tool for ICP storage with ffmpeg compression')
  .version('1.0.0')

program
  .command('upload')
  .description('Upload a video file to ICP storage')
  .requiredOption('-f, --file <path>', 'Video file path')
  .requiredOption('-g, --group <name>', 'Group name')
  .option('-c, --compress', 'Compress video before upload', false)
  .option('-o, --output <path>', 'Output path for compressed video')
  .action(async (options) => {
    try {
      console.log(chalk.blue('=== ICP Batch Upload Tool ===\n'))

      let filePath = options.file

      // ファイルの存在確認
      if (!fs.existsSync(filePath)) {
        console.error(chalk.red(`Error: File not found: ${filePath}`))
        process.exit(1)
      }

      // 圧縮オプションが有効な場合
      if (options.compress) {
        console.log(chalk.yellow('Compressing video with ffmpeg...\n'))

        const outputPath =
          options.output ||
          path.join(
            path.dirname(filePath),
            `compressed_${path.basename(filePath)}`
          )

        await compressVideo(filePath, outputPath)
        filePath = outputPath

        console.log(chalk.green(`✓ Video compressed: ${outputPath}\n`))
      }

      // アップロード
      console.log(chalk.yellow('Uploading to ICP storage...\n'))
      await uploadVideo(filePath, options.group)

      console.log(chalk.green('\n✓ Upload completed successfully!'))
    } catch (error) {
      console.error(chalk.red('\n✗ Upload failed:'), error)
      process.exit(1)
    }
  })

program
  .command('compress')
  .description('Compress a video file using ffmpeg')
  .requiredOption('-f, --file <path>', 'Video file path')
  .requiredOption('-o, --output <path>', 'Output file path')
  .action(async (options) => {
    try {
      console.log(chalk.blue('=== Video Compression ===\n'))

      if (!fs.existsSync(options.file)) {
        console.error(chalk.red(`Error: File not found: ${options.file}`))
        process.exit(1)
      }

      await compressVideo(options.file, options.output)

      console.log(chalk.green('\n✓ Compression completed successfully!'))
    } catch (error) {
      console.error(chalk.red('\n✗ Compression failed:'), error)
      process.exit(1)
    }
  })

program.parse()
