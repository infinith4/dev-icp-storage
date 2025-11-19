import ffmpeg from 'fluent-ffmpeg'
import fs from 'fs'
import path from 'path'
import ora from 'ora'

interface CompressionOptions {
  preset?: string
  crf?: number
  videoBitrate?: string
  audioBitrate?: string
}

export async function compressVideo(
  inputPath: string,
  outputPath: string,
  options?: CompressionOptions
): Promise<void> {
  return new Promise((resolve, reject) => {
    const spinner = ora('Compressing video...').start()

    const preset = options?.preset || process.env.FFMPEG_PRESET || 'medium'
    const crf = options?.crf || parseInt(process.env.FFMPEG_CRF || '23')

    // 入力ファイルのサイズを取得
    const inputStats = fs.statSync(inputPath)
    const inputSizeMB = (inputStats.size / 1024 / 1024).toFixed(2)

    spinner.text = `Compressing video (${inputSizeMB} MB)...`

    ffmpeg(inputPath)
      .outputOptions([
        `-preset ${preset}`,
        `-crf ${crf}`,
        '-c:v libx264',
        '-c:a aac',
        '-b:a 128k',
        '-movflags +faststart',
      ])
      .on('progress', (progress) => {
        if (progress.percent) {
          spinner.text = `Compressing video... ${progress.percent.toFixed(1)}%`
        }
      })
      .on('end', () => {
        const outputStats = fs.statSync(outputPath)
        const outputSizeMB = (outputStats.size / 1024 / 1024).toFixed(2)
        const compressionRatio = (
          (1 - outputStats.size / inputStats.size) *
          100
        ).toFixed(1)

        spinner.succeed(
          `Video compressed: ${inputSizeMB} MB → ${outputSizeMB} MB (${compressionRatio}% reduction)`
        )
        resolve()
      })
      .on('error', (err) => {
        spinner.fail('Compression failed')
        reject(err)
      })
      .save(outputPath)
  })
}

export async function getVideoMetadata(
  filePath: string
): Promise<ffmpeg.FfprobeData> {
  return new Promise((resolve, reject) => {
    ffmpeg.ffprobe(filePath, (err, metadata) => {
      if (err) {
        reject(err)
      } else {
        resolve(metadata)
      }
    })
  })
}
